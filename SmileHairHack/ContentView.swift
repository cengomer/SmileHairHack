//
//  ContentView.swift
//  SmileHairHack
//
//  Created on 2025-11-10.
//

import SwiftUI

struct ContentView: View {
    
    @StateObject private var viewModel = CaptureViewModel()
    
    @State private var showAIChat = false
    
    var body: some View {
        ZStack {
            if !viewModel.hasCompletedOnboarding {
                OnboardingView(viewModel: viewModel)
            } else if viewModel.isComplete {
                GalleryView(viewModel: viewModel) {
                    showAIChat = true
                }
                .transition(.move(edge: .trailing))
            } else {
                captureFlow
                    .background(Color(.systemGroupedBackground).ignoresSafeArea())
            }
        }
        .fullScreenCover(isPresented: $showAIChat) {
            AIChatView(apiKey: UserDefaults.standard.string(forKey: "openrouter_api_key") ?? "")
        }
        .animation(.easeInOut, value: viewModel.isComplete)
    }
    
    private var captureFlow: some View {
        Group {
            if viewModel.flowMode == .fullRotation {
                fullRotationCaptureFlow
            } else {
                sequentialCaptureFlow
            }
        }
    }
    
    private var sequentialCaptureFlow: some View {
        let poseLocked = viewModel.currentAngle.requiresFaceDetection ? viewModel.isPositionCorrect : viewModel.isAngleCorrect
        return VStack(spacing: 16) {
            Spacer(minLength: 32)
            
            ZStack {
                CameraView(viewModel: viewModel)
                    .frame(width: 240, height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(radius: 12)
                
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(poseLocked ? Color.green : Color.white.opacity(0.4), lineWidth: 4)
                    .frame(width: 240, height: 240)
                    .overlay(silhouetteOverlay, alignment: .center)
            }
            
            InstructionVideoView(angleIdentifier: angleKey(viewModel.currentAngle))
                .frame(width: 160, height: 160)
            
            Spacer()
            
            guidanceRow
                .padding(.horizontal, 24)
                .padding(.bottom, 36)
            
            if viewModel.manualRetakeAngle != nil {
                Button("Back to 360° Auto Capture") {
                    viewModel.cancelManualRetake()
                }
                .font(.footnote.bold())
                .padding(.bottom, 16)
            }
        }
    }
    
    private var fullRotationCaptureFlow: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 24)
                
                CameraView(viewModel: viewModel)
                    .frame(width: 260, height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(radius: 12)
                    .padding(.top, 12)
                
                VStack(spacing: 12) {
                    Text("360° Auto Capture")
                        .font(.title2)
                        .fontWeight(.bold)
                    Text(viewModel.autoCaptureStatus)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                
                if viewModel.isRecordingFullRotation || viewModel.rotationProgress > 0 {
                    VStack(spacing: 8) {
                        ProgressView(value: viewModel.rotationProgress)
                            .progressViewStyle(LinearProgressViewStyle(tint: .green))
                            .padding(.horizontal, 32)
                        if viewModel.isRecordingFullRotation {
                            Text("Recording... \(Int(viewModel.rotationProgress * 100))%")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else if viewModel.rotationProgress > 0 && viewModel.rotationProgress < 1 {
                            Text("Processing...")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                autoSnapshotGrid
                    .padding(.horizontal)
            
            Text("Tap any tile to manually retake that angle.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .padding(.horizontal)
                
                if !viewModel.missingAutoAngles.isEmpty && !viewModel.autoSelectedImages.isEmpty {
                    let missingNames = viewModel.missingAutoAngles
                        .map { $0.rawValue }
                        .joined(separator: ", ")
                    Text("Missing: \(missingNames)")
                        .font(.footnote)
                        .foregroundColor(.orange)
                        .padding(.horizontal)
                }
                
                fullRotationButtons
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
            }
            .frame(maxWidth: .infinity)
        }
    }
    
    private var guidanceRow: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Step \(viewModel.capturedImages.count + 1) of 5")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(viewModel.currentAngle.rawValue)
                    .font(.title2)
                    .fontWeight(.bold)
                Text(viewModel.guidanceText)
                    .font(.body)
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                let poseLocked = viewModel.currentAngle.requiresFaceDetection ? viewModel.isPositionCorrect : viewModel.isAngleCorrect
                if let countdown = viewModel.countdownValue {
                    Text("\(countdown)")
                        .font(.system(size: 48, weight: .heavy))
                        .foregroundColor(.accentColor)
                } else if poseLocked {
                    Label("Hold steady", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .foregroundColor(.green)
                } else {
                    Label("Adjust", systemImage: "person.fill.turn.down")
                        .font(.headline)
                        .foregroundColor(.orange)
                }
                ProgressView(value: viewModel.captureProgress)
                    .progressViewStyle(LinearProgressViewStyle(tint: .accentColor))
                    .frame(width: 140)
            }
        }
    }
    
    private var autoSnapshotGrid: some View {
        let columns = [GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: columns, spacing: 16) {
            ForEach(CaptureAngle.allCases, id: \.rawValue) { angle in
                Button(action: {
                    viewModel.switchToManualRetake(for: angle)
                }) {
                    VStack(spacing: 8) {
                        if let image = viewModel.autoSelectedImages[angle] {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 130, height: 130)
                                .clipped()
                                .cornerRadius(16)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.green.opacity(0.8), lineWidth: 3)
                                )
                        } else {
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6]))
                                .foregroundColor(.gray.opacity(0.3))
                                .frame(width: 130, height: 130)
                                .overlay(
                                    Text("Pending")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                )
                        }
                        Text(angle.rawValue)
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isRecordingFullRotation)
            }
        }
    }
    
    private var fullRotationButtons: some View {
        VStack(spacing: 12) {
            if viewModel.isRecordingFullRotation {
                Label("Recording in progress", systemImage: "video.fill")
                    .font(.headline)
                    .foregroundColor(.secondary)
            } else {
                Button(action: {
                    viewModel.requestFullRotationCapture()
                }) {
                    Label(viewModel.autoSelectedImages.isEmpty ? "Start 360 Capture" : "Retake 360 Capture",
                          systemImage: "video.circle.fill")
                        .font(.headline)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(16)
                }
            }
        }
        .padding(.horizontal, 32)
    }
    
    private var silhouetteOverlay: some View {
        Group {
            switch viewModel.currentAngle {
            case .front:
                Image(systemName: "face.smiling")
                    .font(.system(size: 80))
                    .foregroundColor(.white.opacity(0.35))
            case .right45:
                Image(systemName: "person.crop.square.filled.and.at.rectangle.fill")
                    .font(.system(size: 60))
                    .rotationEffect(.degrees(-45))
                    .foregroundColor(.white.opacity(0.35))
            case .left45:
                Image(systemName: "person.crop.square.filled.and.at.rectangle.fill")
                    .font(.system(size: 60))
                    .rotationEffect(.degrees(45))
                    .foregroundColor(.white.opacity(0.35))
            case .top:
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 70))
                    .foregroundColor(.white.opacity(0.3))
            case .back:
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 70))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
    }
    
    private func angleKey(_ angle: CaptureAngle) -> String {
        switch angle {
        case .front: return "front"
        case .right45: return "right45"
        case .left45: return "left45"
        case .top: return "top"
        case .back: return "back"
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}


struct OnboardingView: View {
    @ObservedObject var viewModel: CaptureViewModel
    @State private var name: String = ""
    @State private var age: String = ""
    @State private var sex: String = "Erkek"
    @State private var showDoctors = false
    @FocusState private var focusedField: FormField?
    private let sexOptions = ["Erkek", "Kadın", "Farklı"]
    private let clinicHighlights: [(icon: String, text: String)] = [
        ("star.fill", "15.000'den fazla mutlu misafir"),
        ("stethoscope.circle", "Londra & İstanbul eğitimli cerrahlar"),
        ("shield.checkerboard", "KVKK uyumlu veri güvenliği")
    ]
    private let valuePoints: [(icon: String, title: String, detail: String)] = [
        ("person.crop.circle.badge.checkmark", "Kişiye özel plan", "Profesyonel selfie rehberi ile kusursuz 5 fotoğraf"),
        ("sparkles", "Premium deneyim", "Self Capture Tool ile kliniğe gelmeden ön değerlendirme"),
        ("clock.arrow.circlepath", "Dakik teslim", "30 saniyede hazır ol, doktor ekibine gönder")
    ]
    
    private var gradientBackground: some View {
        LinearGradient(
            colors: [Color(red: 0.02, green: 0.08, blue: 0.21), Color(red: 0.0, green: 0.42, blue: 0.48)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
    
    private var isFormValid: Bool {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard let ageValue = Int(age), (18...75).contains(ageValue) else { return false }
        return true
    }
    
    private var ageError: String? {
        guard !age.isEmpty else { return nil }
        guard let ageValue = Int(age) else { return "Lütfen sadece rakam girin." }
        return (18...75).contains(ageValue) ? nil : "18-75 yaş aralığında olmalısınız."
    }
    
    var body: some View {
        ZStack {
            gradientBackground
            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    headerSection
                    glassCard
                    highlightSection
                }
                .padding(.vertical, 40)
                .padding(.horizontal)
            }
            .simultaneousGesture(TapGesture().onEnded {
                focusedField = nil
            })
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Bitti") {
                        focusedField = nil
                    }
                }
            }
        }
        .sheet(isPresented: $showDoctors) {
            DoctorShowcaseView(doctors: ClinicDoctor.sampleDoctors)
                .presentationDetents([.medium, .large])
        }
    }
    
    private var headerSection: some View {
        VStack(spacing: 16) {
            LogoBadge(imageName: "logo2")
            
            Text("Smile Hair Clinic'e Hoş Geldiniz")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Text("Türkiye'nin en çok tercih edilen saç ekimi kliniği. Dakikalar içinde doktor ekibimize özel çekim setinizi gönderin.")
                .font(.body)
                .foregroundColor(Color.white.opacity(0.85))
                .multilineTextAlignment(.center)
        }
    }
    
    private var glassCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Kişisel Bilgiler")
                .font(.headline)
                .foregroundColor(.white)
            VStack(spacing: 16) {
                floatingField(title: "Ad Soyad", icon: "person.text.rectangle", placeholder: "Örn. Kerem Yılmaz", text: $name)
                    .focused($focusedField, equals: .name)
                floatingField(title: "Yaş", icon: "calendar", placeholder: "Örn. 28", text: $age, keyboard: .numberPad, autocapitalization: .never)
                    .focused($focusedField, equals: .age)
                if let ageError {
                    Text(ageError)
                        .font(.caption)
                        .foregroundColor(.red.opacity(0.9))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Cinsiyet")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                    HStack(spacing: 12) {
                        ForEach(sexOptions, id: \.self) { option in
                            SelectableChip(title: option, isSelected: sex == option) {
                                sex = option
                            }
                        }
                    }
                }
            }
            
            Divider().background(Color.white.opacity(0.4))
            
            VStack(alignment: .leading, spacing: 16) {
                Text("Neden Smile Hair?")
                    .font(.headline)
                    .foregroundColor(.white)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(clinicHighlights, id: \.text) { highlight in
                        InfoRow(icon: highlight.icon, text: highlight.text)
                    }
                }
                Button {
                    showDoctors = true
                } label: {
                    HStack {
                        Image(systemName: "person.3.sequence.fill")
                        Text("Doktorlarımızı Tanıyın")
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(Color(red: 0.66, green: 0.93, blue: 0.92))
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
                }
            }
            
            Button {
                viewModel.completeOnboarding(name: name, age: age, sex: sex)
            } label: {
                Text("Profesyonel Çekime Başla")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(colors: [Color(red: 0.0, green: 0.65, blue: 0.7), Color(red: 0.0, green: 0.83, blue: 0.71)],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing)
                            .opacity(isFormValid ? 1 : 0.4)
                    )
                    .cornerRadius(18)
                    .shadow(color: Color.black.opacity(0.3), radius: 16, x: 0, y: 12)
            }
            .disabled(!isFormValid)
            .padding(.top, 4)
            Text("KVKK kapsamında verileriniz güvenle saklanır.")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.7))
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
    
    private var highlightSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Self Capture Tool Nasıl Çalışır?")
                .font(.headline)
                .foregroundColor(.white)
            VStack(spacing: 16) {
                ForEach(valuePoints, id: \.title) { point in
                    HStack(alignment: .top, spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.15))
                                .frame(width: 48, height: 48)
                            Image(systemName: point.icon)
                                .foregroundColor(.white)
                                .font(.system(size: 20, weight: .semibold))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(point.title)
                                .font(.headline)
                                .foregroundColor(.white)
                            Text(point.detail)
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.8))
                        }
                        Spacer()
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(20)
                }
            }
        }
    }
    
    private func floatingField(title: String,
                               icon: String,
                               placeholder: String,
                               text: Binding<String>,
                               keyboard: UIKeyboardType = .default,
                               autocapitalization: TextInputAutocapitalization = .words) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.8))
            HStack {
                Image(systemName: icon)
                    .foregroundColor(.white.opacity(0.8))
                TextField(placeholder, text: text)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(autocapitalization)
                    .foregroundColor(.white)
            }
            .padding()
            .background(Color.white.opacity(0.08))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
        }
    }
}

private enum FormField {
    case name
    case age
}

struct ClinicDoctor: Identifiable {
    let id = UUID()
    let name: String
    let title: String
    let experience: String
    let highlight: String
    
    static let sampleDoctors: [ClinicDoctor] = [
        ClinicDoctor(name: "Dr. Mehmet Erdoğan", title: "Medikal Direktör", experience: "18 yıl deneyim", highlight: "Safir FUE ve DHI tekniklerinde Avrupa referansı"),
        ClinicDoctor(name: "Dr. Gökhan Gül", title: "Saç Ekimi Uzmanı", experience: "12 yıl deneyim", highlight: "Doğal çizgi tasarımında 10.000+ vaka"),
        ClinicDoctor(name: "Dr. Yasemin Kaplan", title: "Kıdemli Hekim", experience: "9 yıl deneyim", highlight: "Kadın saç restorasyonunda lider")
    ]
}

struct DoctorShowcaseView: View {
    let doctors: [ClinicDoctor]
    
    var body: some View {
        NavigationView {
            List(doctors) { doctor in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(doctor.name)
                            .font(.headline)
                        Spacer()
                        Text(doctor.experience)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Text(doctor.title)
                        .font(.subheadline)
                        .foregroundColor(.accentColor)
                    Text(doctor.highlight)
                        .font(.body)
                }
                .padding(.vertical, 6)
            }
            .navigationTitle("Doktor Ekibimiz")
        }
    }
}

struct InfoRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.white)
                .imageScale(.medium)
            Text(text)
                .foregroundColor(.white)
                .font(.subheadline)
        }
    }
}

struct SelectableChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundColor(isSelected ? .black : Color.white.opacity(0.85))
                .padding(.vertical, 8)
                .padding(.horizontal, 18)
                .background(
                    ZStack {
                        if isSelected {
                            LinearGradient(colors: [Color(red: 0.98, green: 0.88, blue: 0.48),
                                                    Color(red: 0.95, green: 0.67, blue: 0.29)],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing)
                        } else {
                            Color.white.opacity(0.08)
                        }
                    }
                )
                .cornerRadius(18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.white.opacity(isSelected ? 0.0 : 0.2), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

struct LogoBadge: View {
    let imageName: String
    var size: CGFloat = 120
    
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: size, height: size)
            
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing),
                            lineWidth: 1.4
                        )
                )
                .shadow(color: Color.black.opacity(0.35), radius: 18, x: 0, y: 14)
            Image(imageName)
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: size * 0.82, height: size * 0.82)
        }
        .accessibilityHidden(true)
    }
}
