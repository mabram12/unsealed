import SwiftUI
import PhotosUI
import MapKit
import UIKit

struct CreateCapsuleView: View {
    @EnvironmentObject private var store: CapsuleStore
    @EnvironmentObject private var premium: PremiumManager
    @EnvironmentObject private var location: LocationService
    @Environment(\.dismiss) private var dismiss

    @StateObject private var recorder = VoiceRecorder()

    @State private var title = ""
    @State private var message = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var voiceFile: String?
    @State private var voiceDenied = false

    @State private var kind: LockKind = .date
    @State private var unlockDate = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    @State private var birthday = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    @State private var birthdaysAhead = 1
    @State private var placeName = ""
    @State private var placeCoord: CLLocationCoordinate2D?
    @State private var radius: Double = 150
    @State private var mapPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var roughDays = 3
    @State private var sealColor = 0

    @State private var showPaywall = false
    @State private var sealing = false
    @State private var saved = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title (e.g. Open when you're 30)", text: $title)
                    ZStack(alignment: .topLeading) {
                        if message.isEmpty {
                            Text("Dear future me…")
                                .foregroundStyle(.secondary)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                        }
                        TextEditor(text: $message)
                            .frame(minHeight: 160)
                            .scrollContentBackground(.hidden)
                    }
                } header: { Text("Your message") }

                Section { photoSection } header: { Text("Photo") }

                Section { voiceSection } header: { Text("Voice note") } footer: {
                    if !premium.isPremium { Text("Voice notes are part of Unsealed Plus.") }
                }

                Section {
                    Picker("Unlock with", selection: $kind) {
                        ForEach(LockKind.allCases) { k in
                            Label(k.title + (k.isPremium && !premium.isPremium ? " 🔒" : ""), systemImage: k.icon).tag(k)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    lockSettings
                } header: { Text("Lock") } footer: { Text(kind.blurb) }

                Section {
                    HStack(spacing: 14) {
                        ForEach(Theme.sealColors.indices, id: \.self) { i in
                            Button { sealColor = i } label: {
                                Circle()
                                    .fill(Theme.sealColors[i])
                                    .frame(width: 34, height: 34)
                                    .overlay(Circle().stroke(.white, lineWidth: sealColor == i ? 3 : 0))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                } header: { Text("Wax colour") }
            }
            .navigationTitle("New capsule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Seal") { seal() }
                        .bold()
                        .disabled(!canSeal)
                }
            }
            .overlay { if sealing { SealingOverlay(color: Theme.seal(sealColor), symbol: kind.icon) } }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .onChange(of: photoItem) { _, item in
                Task {
                    guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
                    if let img = UIImage(data: data), let jpg = img.jpegData(compressionQuality: 0.82) {
                        photoData = jpg
                    }
                }
            }
            .onChange(of: kind) { _, k in
                if k.isPremium && !premium.isPremium {
                    showPaywall = true
                    kind = .date
                }
                if k == .place { location.request() }
            }
            .onDisappear {
                recorder.stopRecording()
                recorder.stopPlayback()
                if !saved, let v = voiceFile { store.removeMedia(v) }
            }
            .alert("Microphone access is off", isPresented: $voiceDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Turn it on in Settings > Unsealed to record a voice note.")
            }
        }
    }

    // MARK: - Sections

    @ViewBuilder private var photoSection: some View {
        if let photoData, let img = UIImage(data: photoData) {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .frame(maxHeight: 220)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            Button("Remove photo", role: .destructive) {
                self.photoData = nil
                photoItem = nil
            }
        } else {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label("Add a photo", systemImage: "photo.badge.plus")
            }
        }
    }

    @ViewBuilder private var voiceSection: some View {
        if recorder.isRecording {
            HStack {
                Circle().fill(.red).frame(width: 10, height: 10)
                    .opacity(recorder.level > 0.1 ? 1 : 0.4)
                Text(timeString(recorder.elapsed)).monospacedDigit()
                LevelBar(level: recorder.level)
                Button("Stop") { recorder.stopRecording() }.bold()
            }
        } else if let voiceFile {
            HStack {
                Button {
                    recorder.isPlaying ? recorder.stopPlayback() : recorder.play(store.mediaURL(voiceFile))
                } label: {
                    Label(recorder.isPlaying ? "Stop" : "Play back", systemImage: recorder.isPlaying ? "stop.fill" : "play.fill")
                }
                Spacer()
                Button("Re-record", role: .destructive) {
                    recorder.stopPlayback()
                    store.removeMedia(voiceFile)
                    self.voiceFile = nil
                }
                .buttonStyle(.borderless)
            }
        } else {
            Button {
                startRecording()
            } label: {
                Label(premium.isPremium ? "Record up to 3 minutes" : "Record a voice note 🔒", systemImage: "mic.fill")
            }
        }
    }

    @ViewBuilder private var lockSettings: some View {
        switch kind {
        case .date:
            DatePicker("Opens", selection: $unlockDate, in: Date().addingTimeInterval(60)..., displayedComponents: [.date, .hourAndMinute])
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    preset("1 week", .day, 7)
                    preset("1 month", .month, 1)
                    preset("6 months", .month, 6)
                    preset("1 year", .year, 1)
                    preset("5 years", .year, 5)
                    preset("10 years", .year, 10)
                }
            }
        case .birthday:
            DatePicker("My birthday", selection: $birthday, displayedComponents: .date)
            Stepper(birthdaysAhead == 1 ? "My next birthday" : "\(birthdaysAhead) birthdays from now", value: $birthdaysAhead, in: 1...30)
            if let d = birthdayUnlockDate {
                LabeledContent("Opens", value: DateText.dayTime.string(from: d))
            }
        case .place:
            TextField("Name this place (e.g. Mum's kitchen)", text: $placeName)
            MapReader { proxy in
                Map(position: $mapPosition) {
                    UserAnnotation()
                    if let placeCoord {
                        Marker(placeName.isEmpty ? "Capsule" : placeName, systemImage: "envelope.fill", coordinate: placeCoord)
                            .tint(Theme.seal(sealColor))
                        MapCircle(center: placeCoord, radius: radius)
                            .foregroundStyle(Theme.glow.opacity(0.2))
                            .stroke(Theme.glow, lineWidth: 1)
                    }
                }
                .onTapGesture { pt in
                    if let c = proxy.convert(pt, from: .local) { placeCoord = c }
                }
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            Button {
                if let loc = location.lastLocation {
                    placeCoord = loc.coordinate
                    mapPosition = .region(MKCoordinateRegion(center: loc.coordinate, latitudinalMeters: 800, longitudinalMeters: 800))
                } else {
                    location.request()
                }
            } label: {
                Label("Use where I am now", systemImage: "location.fill")
            }
            VStack(alignment: .leading) {
                Text("Radius: \(Int(radius)) m")
                Slider(value: $radius, in: 50...1000, step: 50)
            }
            Text("Tap the map to drop the pin. It opens the next time you're within the circle with Unsealed open (at least an hour after sealing).")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .roughDays:
            Stepper("\(roughDays) rough day\(roughDays == 1 ? "" : "s") in a row", value: $roughDays, in: 1...14)
            Text("Check in each day with ☀️ ⛅️ 🌧️. When you log this many 🌧️ days in a row, this note from a better day unlocks.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func preset(_ label: String, _ comp: Calendar.Component, _ value: Int) -> some View {
        Button(label) {
            if let d = Calendar.current.date(byAdding: comp, value: value, to: Date()) { unlockDate = d }
        }
        .buttonStyle(.bordered)
        .font(.caption)
    }

    // MARK: - Logic

    private var birthdayUnlockDate: Date? {
        let cal = Calendar.current
        let md = cal.dateComponents([.month, .day], from: birthday)
        var comps = DateComponents()
        comps.month = md.month
        comps.day = md.day
        comps.hour = 9
        guard let next = cal.nextDate(after: Date(), matching: comps, matchingPolicy: .nextTimePreservingSmallerComponents) else { return nil }
        return cal.date(byAdding: .year, value: birthdaysAhead - 1, to: next)
    }

    private var canSeal: Bool {
        let hasContent = !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || photoData != nil || voiceFile != nil
        guard hasContent, !recorder.isRecording else { return false }
        if kind == .place && placeCoord == nil { return false }
        return true
    }

    private func startRecording() {
        guard premium.isPremium else { showPaywall = true; return }
        Task {
            let ok = await recorder.requestPermission()
            guard ok else { voiceDenied = true; return }
            let name = "voice-\(UUID().uuidString).m4a"
            if recorder.start(to: store.mediaURL(name)) {
                voiceFile = name
            }
        }
    }

    private func cancel() {
        dismiss()
    }

    private func seal() {
        var lock = CapsuleLock(kind: kind)
        switch kind {
        case .date: lock.unlockDate = unlockDate
        case .birthday: lock.unlockDate = birthdayUnlockDate
        case .place:
            lock.latitude = placeCoord?.latitude
            lock.longitude = placeCoord?.longitude
            lock.radiusMeters = radius
            lock.placeName = placeName.trimmingCharacters(in: .whitespaces)
        case .roughDays: lock.roughDaysNeeded = roughDays
        }
        var photoFile: String?
        if let photoData { photoFile = store.savePhoto(photoData) }
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        let capsule = TimeCapsule(
            title: trimmedTitle.isEmpty ? "A note for future me" : trimmedTitle,
            message: message,
            photoFile: photoFile,
            voiceFile: voiceFile,
            lock: lock,
            sealColorIndex: sealColor)
        saved = true
        recorder.stopPlayback()
        if lock.unlockDate != nil || kind == .place || kind == .roughDays {
            NotificationScheduler.requestAuthorization()
        }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { sealing = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            store.add(capsule)
            dismiss()
        }
    }

    private func timeString(_ t: TimeInterval) -> String {
        String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)
    }
}

struct LevelBar: View {
    var level: Float
    var body: some View {
        GeometryReader { geo in
            Capsule().fill(.white.opacity(0.12))
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.glow)
                        .frame(width: geo.size.width * CGFloat(level))
                        .animation(.linear(duration: 0.1), value: level)
                }
        }
        .frame(height: 6)
    }
}

struct SealingOverlay: View {
    let color: Color
    let symbol: String
    @State private var drop = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 20) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Theme.paper)
                        .frame(width: 220, height: 140)
                    WaxSeal(color: color, symbol: symbol, size: 84)
                        .scaleEffect(drop ? 1 : 2.4)
                        .opacity(drop ? 1 : 0)
                        .rotationEffect(.degrees(drop ? 0 : -25))
                }
                Text("Sealed.")
                    .font(.system(.title, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.paper)
                    .opacity(drop ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.15)) { drop = true }
        }
    }
}
