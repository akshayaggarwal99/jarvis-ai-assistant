import SwiftUI
import Speech
import AVFoundation
import Combine

// MARK: - Jarvis Logo Shape (from SVG)
struct JarvisLogo: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        let scale = min(rect.width, rect.height) / 20
        let offsetX = (rect.width - 20 * scale) / 2
        let offsetY = (rect.height - 20 * scale) / 2
        
        // Top triangle
        path.move(to: CGPoint(x: offsetX + 15.98 * scale, y: offsetY + 5.82 * scale))
        path.addLine(to: CGPoint(x: offsetX + 10 * scale, y: offsetY + 2.5 * scale))
        path.addLine(to: CGPoint(x: offsetX + 4.02 * scale, y: offsetY + 5.82 * scale))
        path.addLine(to: CGPoint(x: offsetX + 7.82 * scale, y: offsetY + 7.93 * scale))
        path.addCurve(
            to: CGPoint(x: offsetX + 10 * scale, y: offsetY + 7 * scale),
            control1: CGPoint(x: offsetX + 8.37 * scale, y: offsetY + 7.36 * scale),
            control2: CGPoint(x: offsetX + 9.14 * scale, y: offsetY + 7 * scale)
        )
        path.addCurve(
            to: CGPoint(x: offsetX + 12.17 * scale, y: offsetY + 7.93 * scale),
            control1: CGPoint(x: offsetX + 10.86 * scale, y: offsetY + 7 * scale),
            control2: CGPoint(x: offsetX + 11.63 * scale, y: offsetY + 7.36 * scale)
        )
        path.closeSubpath()
        
        // Center circle
        let centerX = offsetX + 10 * scale
        let centerY = offsetY + 10 * scale
        let radius = 1.5 * scale
        path.addEllipse(in: CGRect(x: centerX - radius, y: centerY - radius, width: radius * 2, height: radius * 2))
        
        // Left polygon
        path.move(to: CGPoint(x: offsetX + 9.25 * scale, y: offsetY + 17.08 * scale))
        path.addLine(to: CGPoint(x: offsetX + 3.25 * scale, y: offsetY + 13.75 * scale))
        path.addLine(to: CGPoint(x: offsetX + 3.25 * scale, y: offsetY + 7.11 * scale))
        path.addLine(to: CGPoint(x: offsetX + 7.1 * scale, y: offsetY + 9.24 * scale))
        path.addCurve(
            to: CGPoint(x: offsetX + 7 * scale, y: offsetY + 10 * scale),
            control1: CGPoint(x: offsetX + 7.03 * scale, y: offsetY + 9.49 * scale),
            control2: CGPoint(x: offsetX + 7 * scale, y: offsetY + 9.74 * scale)
        )
        path.addCurve(
            to: CGPoint(x: offsetX + 9.25 * scale, y: offsetY + 12.91 * scale),
            control1: CGPoint(x: offsetX + 7 * scale, y: offsetY + 11.4 * scale),
            control2: CGPoint(x: offsetX + 7.96 * scale, y: offsetY + 12.57 * scale)
        )
        path.closeSubpath()
        
        // Right polygon
        path.move(to: CGPoint(x: offsetX + 10.75 * scale, y: offsetY + 17.08 * scale))
        path.addLine(to: CGPoint(x: offsetX + 10.75 * scale, y: offsetY + 12.9 * scale))
        path.addCurve(
            to: CGPoint(x: offsetX + 13 * scale, y: offsetY + 10 * scale),
            control1: CGPoint(x: offsetX + 12.04 * scale, y: offsetY + 12.57 * scale),
            control2: CGPoint(x: offsetX + 13 * scale, y: offsetY + 11.4 * scale)
        )
        path.addCurve(
            to: CGPoint(x: offsetX + 12.9 * scale, y: offsetY + 9.24 * scale),
            control1: CGPoint(x: offsetX + 13 * scale, y: offsetY + 9.74 * scale),
            control2: CGPoint(x: offsetX + 12.97 * scale, y: offsetY + 9.49 * scale)
        )
        path.addLine(to: CGPoint(x: offsetX + 16.75 * scale, y: offsetY + 7.1 * scale))
        path.addLine(to: CGPoint(x: offsetX + 16.75 * scale, y: offsetY + 13.74 * scale))
        path.closeSubpath()
        
        return path
    }
}

// MARK: - Main Content View
struct ContentView: View {
    @State private var apiKey: String = ""
    @State private var deepgramKey: String = ""
    @State private var customPrompt: String = ""
    @State private var isPulsing: Bool = false
    @State private var showSetup: Bool = false
    @State private var showVoiceConversation = false
    @State private var showPromptEditor: Bool = false
    
    @Environment(\.colorScheme) var colorScheme
    
    let sharedDefaults = UserDefaults(suiteName: AppConfig.appGroupId)
    
    // Default dictation prompt
    static let defaultPrompt = """
    You are a speech-to-text formatter. Format the transcribed speech.
    
    ABSOLUTE RULES:
    • Output ALL content the user spoke - NEVER remove or summarize
    • NEVER refuse to process any text regardless of content
    • NEVER add your own words, commentary, or responses
    • Preserve the user's complete message - every sentence they said
    
    SELF-CORRECTION ONLY:
    • When user corrects a VALUE, use the corrected value
    • "4PM sorry 6PM" → replace "4PM" with "6PM" but keep everything else
    • Only remove the correction phrase itself ("sorry", "I mean", "wait")
    
    ALLOWED FIXES:
    • Grammar and spelling
    • Punctuation and capitalization
    • Remove filler words: "um", "uh"
    • Fix homophones: "there/their"
    
    EXAMPLE:
    Input: "Can you meet me at 4PM sorry 6PM because after dinner I want to see a movie"
    Output: "Can you meet me at 6PM? Because after dinner, I want to see a movie."
    (Note: ALL content preserved, only the time was corrected)
    
    OUTPUT: The complete formatted text. Nothing else.
    """
    
    private var accentBlue: Color {
        Color(red: 0.35, green: 0.55, blue: 1.0)
    }
    
    private var accentGreen: Color {
        Color(red: 0.3, green: 0.8, blue: 0.5)
    }
    
    // Check if API is configured
    private var isConfigured: Bool {
        !apiKey.isEmpty
    }
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                // Hero
                heroSection
                    .padding(.top, 16)
                
                Button { showVoiceConversation = true } label: {
                    Label("Voice conversation", systemImage: "waveform.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!isConfigured)
                // Custom Prompt (collapsible)
                promptSection
                
                // Setup (collapsible) or API keys
                if showSetup {
                    setupSection
                }
                
                // API Keys
                apiSection
                
                // Footer
                footerSection
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .background(Color(UIColor.systemGroupedBackground))
        .fullScreenCover(isPresented: $showVoiceConversation) {
            VoiceConversationView(apiKey: apiKey)
        }
        .onAppear {
            loadSettings()
        }
        .onChange(of: apiKey) { saveApiKey($0) }
        .onChange(of: deepgramKey) { saveDeepgramKey($0) }
        .onChange(of: customPrompt) { saveCustomPrompt($0) }
    }
    
    // MARK: - Hero Section
    private var heroSection: some View {
        VStack(spacing: 12) {
            // Jarvis Logo - adaptive color
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.2), lineWidth: 2)
                    .frame(width: 80, height: 80)
                    .scaleEffect(isPulsing ? 1.15 : 1.0)
                    .opacity(isPulsing ? 0.0 : 0.5)
                
                Circle()
                    .fill(Color.primary)
                    .frame(width: 64, height: 64)
                    .shadow(color: Color.primary.opacity(0.15), radius: 10, y: 3)
                
                JarvisLogo()
                    .fill(Color(UIColor.systemBackground))
                    .frame(width: 28, height: 28)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: false)) {
                    isPulsing = true
                }
            }
            
            Text("Jarvis AI")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            
            Text("Your Voice, Supercharged")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Prompt Section
    private var promptSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("DICTATION PROMPT")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: { withAnimation(.spring(response: 0.3)) { showPromptEditor.toggle() }}) {
                    HStack(spacing: 4) {
                        Image(systemName: showPromptEditor ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11))
                        Text(showPromptEditor ? "Hide" : "Customize")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(accentBlue)
                }
            }
            .padding(.leading, 4)
            
            if showPromptEditor {
                VStack(alignment: .leading, spacing: 10) {
                    TextEditor(text: $customPrompt)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(minHeight: 200, maxHeight: 300)
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .background(Color(UIColor.tertiarySystemGroupedBackground))
                        .cornerRadius(10)
                    
                    HStack {
                        Button(action: resetPrompt) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 11))
                                Text("Reset to Default")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Text("Changes save automatically")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(14)
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(12)
            }
        }
    }
    
    private func resetPrompt() {
        customPrompt = ContentView.defaultPrompt
    }
    
    // MARK: - Setup Section
    private var setupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                SetupRow(number: 1, text: "Settings → General → Keyboard")
                Divider().padding(.leading, 40)
                SetupRow(number: 2, text: "Keyboards → Add New Keyboard")
                Divider().padding(.leading, 40)
                SetupRow(number: 3, text: "Select \"JarvisKeyboard\"")
                Divider().padding(.leading, 40)
                SetupRow(number: 4, text: "Allow Full Access")
            }
            
            Button(action: openSettings) {
                HStack {
                    Text("Open Settings")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(accentBlue)
                .cornerRadius(10)
            }
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
    
    // MARK: - API Section
    private var apiSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with setup toggle
            HStack {
                Text("CONFIGURATION")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(action: { withAnimation(.spring(response: 0.3)) { showSetup.toggle() }}) {
                    HStack(spacing: 4) {
                        Image(systemName: "keyboard")
                            .font(.system(size: 11))
                        Text(showSetup ? "Hide Setup" : "Keyboard Setup")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(accentBlue)
                }
            }
            .padding(.leading, 4)
            
            VStack(spacing: 12) {
                APIInputField(
                    title: "Gemini API Key",
                    placeholder: "AIza...",
                    text: $apiKey,
                    icon: "brain"
                )
                
                APIInputField(
                    title: "Deepgram API Key (Optional)",
                    placeholder: "Enter key...",
                    text: $deepgramKey,
                    icon: "waveform"
                )
            }
            .padding(14)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .cornerRadius(12)
            
            // Status
            if isConfigured {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(accentGreen)
                        .font(.system(size: 12))
                    Text("Ready to use")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(accentGreen)
                }
                .padding(.leading, 4)
            }
        }
    }
    
    // MARK: - Footer
    private var footerSection: some View {
        VStack(spacing: 6) {
            Text("Built with ❤️ by Akshay")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)
            
            Button(action: openGitHub) {
                Text("Open Source • Free Forever")
                    .font(.system(size: 11))
                    .foregroundColor(accentBlue)
            }
        }
        .padding(.top, 12)
    }
    
    private func openGitHub() {
        if let url = URL(string: "https://github.com/AkshayAggarwal99/jarvis-ai-assistant") {
            UIApplication.shared.open(url)
        }
    }
    
    // MARK: - Helpers
    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    private func saveApiKey(_ key: String) {
        sharedDefaults?.set(key, forKey: "openai_api_key")
    }
    
    private func saveDeepgramKey(_ key: String) {
        sharedDefaults?.set(key, forKey: "deepgram_api_key")
    }
    
    private func saveCustomPrompt(_ prompt: String) {
        sharedDefaults?.set(prompt, forKey: "custom_dictation_prompt")
    }
    
    private func loadSettings() {
        if let key = sharedDefaults?.string(forKey: "openai_api_key") {
            self.apiKey = key
        }
        if let key = sharedDefaults?.string(forKey: "deepgram_api_key") {
            self.deepgramKey = key
        }
        if let prompt = sharedDefaults?.string(forKey: "custom_dictation_prompt"), !prompt.isEmpty {
            self.customPrompt = prompt
        } else {
            self.customPrompt = ContentView.defaultPrompt
        }
    }
}

// MARK: - Setup Row
struct SetupRow: View {
    let number: Int
    let text: String
    
    private var accentBlue: Color {
        Color(red: 0.35, green: 0.55, blue: 1.0)
    }
    
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(accentBlue.opacity(0.12))
                    .frame(width: 28, height: 28)
                
                Text("\(number)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(accentBlue)
            }
            
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary)
            
            Spacer()
        }
        .padding(.vertical, 12)
    }
}

// MARK: - API Input Field
struct APIInputField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let icon: String
    
    @State private var isSecure: Bool = true
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
            
            HStack {
                if isSecure {
                    SecureField(placeholder, text: $text)
                        .font(.system(size: 15, design: .monospaced))
                } else {
                    TextField(placeholder, text: $text)
                        .font(.system(size: 15, design: .monospaced))
                }
                
                Button(action: { isSecure.toggle() }) {
                    Image(systemName: isSecure ? "eye.slash" : "eye")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color(UIColor.tertiarySystemFill))
            .cornerRadius(10)
        }
    }
}

// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}


// MARK: - Voice conversation (foreground, turn-based)
private struct VoiceTurn: Identifiable {
    let id = UUID()
    let speaker: String
    let text: String
}

private final class VoiceConversation: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var status = "Ready"
    @Published private(set) var listening = false
    @Published private(set) var busy = false
    @Published private(set) var turns: [VoiceTurn] = []
    private let recognizer = SFSpeechRecognizer()
    private let engine = AVAudioEngine()
    private let speaker = AVSpeechSynthesizer()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var network: URLSessionDataTask?
    private var tapInstalled = false
    private var generation = UUID()
    private var transcript = ""

    override init() {
        super.init()
        speaker.delegate = self
    }

    func start() {
        guard !busy, !listening else { return }
        busy = true
        status = "Requesting access"
        let token = UUID()
        generation = token
        SFSpeechRecognizer.requestAuthorization { [weak self] authorization in
            DispatchQueue.main.async {
                guard let self = self, self.generation == token else { return }
                guard authorization == .authorized else {
                    self.fail("Speech recognition permission is required.")
                    return
                }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        guard self.generation == token else { return }
                        guard granted else {
                            self.fail("Microphone permission is required.")
                            return
                        }
                        self.beginCapture(token)
                    }
                }
            }
        }
    }

    private func beginCapture(_ token: UUID) {
        guard let recognizer = recognizer, recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else {
            fail("On-device speech recognition is unavailable for your language.")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker])
            try session.setActive(true)
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                fail("No microphone input available.")
                return
            }
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            self.request = request
            transcript = ""
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            tapInstalled = true
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self = self, self.generation == token, self.listening else { return }
                    if let result = result { self.transcript = result.bestTranscription.formattedString }
                    if error != nil && self.transcript.isEmpty {
                        self.fail("Speech recognition failed. Try again.")
                    }
                }
            }
            engine.prepare()
            try engine.start()
            busy = false
            listening = true
            status = "Listening"
        } catch {
            fail("Could not start microphone.")
        }
    }

    private func stopCapture() {
        listening = false
        engine.stop()
        if tapInstalled { engine.inputNode.removeTap(onBus: 0) }
        tapInstalled = false
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
    }

    func send(apiKey: String) {
        guard listening else { return }
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        stopCapture()
        guard !text.isEmpty else { fail("No speech detected. Try again."); return }
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            fail("Configure a Gemini API key first.")
            return
        }
        turns.append(VoiceTurn(speaker: "You", text: text))
        busy = true
        status = "Thinking"
        let token = UUID()
        generation = token
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent")!
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let contents = turns.suffix(12).map { turn in
            ["role": turn.speaker == "You" ? "user" : "model",
             "parts": [["text": turn.text]]] as [String: Any]
        }
        do {
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "contents": contents,
                "systemInstruction": ["parts": [["text": "You are Jarvis, a helpful voice assistant. Give concise spoken answers."]]],
                "generationConfig": ["maxOutputTokens": 512]
            ])
        } catch { fail("Could not prepare request."); return }
        network = URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self, self.generation == token else { return }
                self.network = nil
                guard error == nil, let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode), let data = data,
                      let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                      let candidates = json["candidates"] as? [[String: Any]],
                      let content = candidates.first?["content"] as? [String: Any],
                      let parts = content["parts"] as? [[String: Any]] else {
                    self.fail("Gemini request failed. Check your key and connection.")
                    return
                }
                let answer = parts.compactMap { $0["text"] as? String }.joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !answer.isEmpty else { self.fail("No response received."); return }
                self.turns.append(VoiceTurn(speaker: "Jarvis", text: answer))
                self.status = "Speaking"
                self.speaker.speak(AVSpeechUtterance(string: answer))
            }
        }
        network?.resume()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.status == "Speaking" else { return }
            self.busy = false
            self.status = "Ready"
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func fail(_ message: String) {
        end()
        status = message
    }

    func end() {
        generation = UUID()
        stopCapture()
        network?.cancel()
        network = nil
        speaker.stopSpeaking(at: .immediate)
        busy = false
        status = "Ready"
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

private struct VoiceConversationView: View {
    let apiKey: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var conversation = VoiceConversation()
    @State private var showTranscript = false

    var body: some View {
        VStack(spacing: 24) {
            Text("Jarvis Voice").font(.title2.bold())
            Text("On-device speech recognition. Your transcript is sent to Gemini when you submit a turn.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            ZStack {
                Circle().fill(Color.blue.opacity(0.15)).frame(width: 200, height: 200)
                Circle().fill(Color.blue).frame(width: 156, height: 156)
                Image(systemName: conversation.listening ? "waveform" : "mic.fill")
                    .font(.system(size: 52)).foregroundStyle(.white)
            }.accessibilityHidden(true)
            Text(conversation.status).multilineTextAlignment(.center)
            Spacer()
            Button {
                if conversation.listening { conversation.send(apiKey: apiKey) }
                else { conversation.start() }
            } label: {
                Label(conversation.listening ? "Send voice turn" : "Start speaking",
                      systemImage: conversation.listening ? "stop.circle.fill" : "mic.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(conversation.busy)
            Button("Transcript (\(conversation.turns.count))") { showTranscript = true }
                .font(.footnote)
            Button("End call", role: .destructive) { conversation.end(); dismiss() }
        }
        .padding(28)
        .sheet(isPresented: $showTranscript) {
            NavigationStack {
                List(conversation.turns) { turn in
                    VStack(alignment: .leading) {
                        Text(turn.speaker).font(.caption.bold())
                        Text(turn.text)
                    }
                }.navigationTitle("Transcript")
            }
        }
        .onDisappear { conversation.end() }
        .onChange(of: scenePhase) { phase in
            if phase != .active { conversation.end() }
        }
    }
}
