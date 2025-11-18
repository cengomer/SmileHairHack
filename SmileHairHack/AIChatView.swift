import SwiftUI

struct AIChatMessage: Identifiable {
    enum Role {
        case user
        case assistant
        case notice
    }
    let id = UUID()
    let role: Role
    let content: String
}

struct AIChatView: View {
    @State private var apiKey: String
    @State private var messages: [AIChatMessage] = [
        AIChatMessage(role: .assistant, content: "Merhaba! Ben Smile Hair Clinic dijital asistanıyım. Doktor ekibimiz, süreçler, fiyatlandırma ve çektiğiniz fotoğraflarla ilgili sorularınızı bekliyorum.")
    ]
    @State private var inputText: String = ""
    @State private var isSending = false
    @State private var isAPISectionExpanded = false
    @FocusState private var isInputFocused: Bool
    private let service = OpenRouterService()
    private let systemPrompt = """
Sen Smile Hair Clinic'in (https://www.smilehairclinic.com) Türkçe konuşan dijital asistanısın. Kullanıcıya empatik, profesyonel ve tıbbi olarak doğru cevaplar ver. Doktor ekibimizi tanıt, operasyon sürecini ve beklentileri açıkla, kullanıcıyı uygun olduğunda randevu almaya yönlendir. Gerektiğinde web sitesindeki içeriklere atıf yap.
"""
    private let quickPrompts = [
        "Doktorlar kimler?",
        "Operasyon nasıl ilerliyor?",
        "Fiyatlandırma hakkında bilgi",
        "Operasyon sonrası bakım",
        "Fotoğraflarımı değerlendirebilir misin?"
    ]
    
    init(apiKey: String) {
        _apiKey = State(initialValue: apiKey)
    }
    
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.03, green: 0.05, blue: 0.18),
                                    Color(red: 0.0, green: 0.45, blue: 0.53)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
            .ignoresSafeArea()
            VStack(spacing: 18) {
                headerCard
                apiKeyAccordion
                conversationPanel
                quickPromptChips
                composer
            }
            .padding(.horizontal)
            .padding(.vertical, 22)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") {
                    isInputFocused = false
                }
            }
        }
    }
    
    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(colors: [Color(red: 0.0, green: 0.8, blue: 0.75),
                                                    Color(red: 0.0, green: 0.55, blue: 0.72)],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing)
                        )
                        .frame(width: 68, height: 68)
                    Image(systemName: "person.text.rectangle")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Smile Hair Dijital Asistanı")
                        .font(.title3.weight(.bold))
                        .foregroundColor(.white)
                    Text("DeepSeek V3.1 ile güçlendirilen saç ekimi danışmanınız")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                    
                }

                Spacer()
            }
            HStack(spacing: 12) {
                Label("24/7 destek", systemImage: "sparkles")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
                Label("Veri güvencesi", systemImage: "lock.shield")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
    
    private var apiKeyAccordion: some View {
        DisclosureGroup(isExpanded: $isAPISectionExpanded) {
            VStack(alignment: .leading, spacing: 8) {
                SecureField("OpenRouter anahtarınızı girin", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: apiKey) { newValue in
                        UserDefaults.standard.setValue(newValue, forKey: "openrouter_api_key")
                    }
                Text("Anahtarınız sadece bu cihazda saklanır ve üçüncü taraflarla paylaşılmaz.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
                Link("OpenRouter'dan ücretsiz anahtar alın", destination: URL(string: "https://openrouter.ai")!)
                    .font(.caption.weight(.semibold))
            }
            .padding(.top, 8)
        } label: {
            HStack {
                Image(systemName: "key.fill")
                Text(apiKey.isEmpty ? "API Anahtarı gerekli" : "API Anahtarınız kaydedildi")
                Spacer()
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(isAPISectionExpanded ? 180 : 0))
            }
            .foregroundColor(.white)
        }
        .padding()
        .background(Color.white.opacity(0.07))
        .cornerRadius(18)
    }
    
    private var conversationPanel: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 14) {
                    ForEach(messages) { message in
                        MessageBubble(message: message)
                            .transition(.opacity)
                    }
                    Color.clear
                        .frame(height: 1)
                        .id("ConversationBottom")
                }
                .padding()
            }
            .background(Color.white.opacity(0.04))
            .cornerRadius(26)
            .onTapGesture {
                isInputFocused = false
            }
            .onChange(of: messages.count) { _ in
                withAnimation {
                    proxy.scrollTo("ConversationBottom", anchor: .bottom)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
    
    private var quickPromptChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(quickPrompts, id: \.self) { prompt in
                    Button {
                        inputText = prompt
                    } label: {
                        Text(prompt)
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 16)
                            .background(Color.white.opacity(0.08))
                            .cornerRadius(16)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }
    
    private var composer: some View {
        HStack(spacing: 12) {
            TextField("Sorunuzu Türkçe yazın...", text: $inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .padding()
                .foregroundColor(.white)
                .background(Color.white.opacity(0.08))
                .cornerRadius(20)
                .focused($isInputFocused)
            Button(action: sendMessage) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(colors: [Color(red: 0.0, green: 0.83, blue: 0.71),
                                                    Color(red: 0.0, green: 0.59, blue: 0.74)],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing)
                        )
                        .frame(width: 54, height: 54)
                    if isSending {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .foregroundColor(.white)
                            .font(.title3)
                    }
                }
            }
            .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
        }
    }
    
    private func sendMessage() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            messages.append(AIChatMessage(role: .notice, content: "Lütfen OpenRouter API anahtarınızı ekleyin."))
            inputText = ""
            return
        }
        inputText = ""
        messages.append(AIChatMessage(role: .user, content: trimmed))
        isSending = true
        Task {
            do {
                let history = buildHistory(with: trimmed)
                let reply = try await service.send(messages: history, apiKey: apiKey)
                await MainActor.run {
                    let text = reply.isEmpty ? "Sorunuzu tekrar alabilir miyim?" : reply
                    messages.append(AIChatMessage(role: .assistant, content: text))
                    isSending = false
                }
            } catch {
                await MainActor.run {
                    messages.append(AIChatMessage(role: .assistant, content: "Şu anda sunucuya ulaşamadım. Lütfen anahtarınızı kontrol edip tekrar deneyin."))
                    isSending = false
                }
            }
        }
    }
    
    private func buildHistory(with latestUserMessage: String) -> [OpenRouterMessage] {
        var history: [OpenRouterMessage] = [OpenRouterMessage(role: "system", content: systemPrompt)]
        for message in messages {
            let role: String
            switch message.role {
            case .assistant:
                role = "assistant"
            case .user:
                role = "user"
            case .notice:
                continue
            }
            history.append(OpenRouterMessage(role: role, content: message.content))
        }
        history.append(OpenRouterMessage(role: "user", content: latestUserMessage))
        return history
    }
}

private struct MessageBubble: View {
    let message: AIChatMessage
    
    var body: some View {
        HStack {
            if message.role == .user {
                Spacer(minLength: 40)
            }
            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 6) {
                if message.role == .assistant {
                    Label("Smile Hair Uzmanı", systemImage: "stethoscope")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.7))
                }
                Text(message.content)
                    .foregroundColor(.white)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(bubbleColor)
                    .cornerRadius(18)
            }
            if message.role == .assistant || message.role == .notice {
                Spacer(minLength: 40)
            }
        }
    }
    
    private var bubbleColor: Color {
        switch message.role {
        case .assistant:
            return Color.white.opacity(0.08)
        case .user:
            return Color(red: 0.0, green: 0.74, blue: 0.78)
        case .notice:
            return Color.orange.opacity(0.3)
        }
    }
}
