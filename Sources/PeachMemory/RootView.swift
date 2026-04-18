import SwiftUI

enum AppScreen: Hashable {
    case dashboard
    case library
    case quiz
    case notebook
    case settings
}

struct RootView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var guideCenter: GuideCenter
    @State private var selection: AppScreen = .dashboard
    @State private var showWelcomeOverlay = false

    private let welcomeKey = "PeachMemory.dismissedWelcomeOverlay.v2"

    var body: some View {
        let currentTheme = selection.screenTheme(for: colorScheme)

        ZStack {
            currentTheme.backgroundGradient
                .ignoresSafeArea()

            ZStack(alignment: .topTrailing) {
                TabView(selection: $selection) {
                    DashboardView {
                        selection = .quiz
                    }
                    .tabItem {
                        Label("홈", systemImage: "sparkles.rectangle.stack")
                    }
                    .tag(AppScreen.dashboard)

                    StudySetsView {
                        selection = .quiz
                    }
                    .tabItem {
                        Label("세트 관리", systemImage: "square.stack.3d.up")
                    }
                    .tag(AppScreen.library)

                    QuizView(isActive: selection == .quiz)
                        .tabItem {
                            Label("시험", systemImage: "checklist.checked")
                        }
                        .tag(AppScreen.quiz)

                    MistakeNotebookView {
                        selection = .quiz
                    }
                    .tabItem {
                        Label("오답노트", systemImage: "book.closed")
                    }
                    .tag(AppScreen.notebook)

                    SettingsView()
                        .tabItem {
                            Label("설정", systemImage: "slider.horizontal.3")
                        }
                        .tag(AppScreen.settings)
                }

                VStack(alignment: .trailing, spacing: 12) {
                    Button {
                        guideCenter.toggle(from: selection)
                    } label: {
                        Image(systemName: guideCenter.isPresented ? "questionmark.circle.fill" : "questionmark.circle")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(guideCenter.isPresented ? Color.white : (colorScheme == .dark ? PeachTheme.text : currentTheme.deepAccent))
                            .padding(12)
                            .background(
                                Circle()
                                    .fill(guideCenter.isPresented ? currentTheme.deepAccent : currentTheme.secondaryButtonFill.opacity(colorScheme == .dark ? 0.96 : 1))
                                    .overlay(
                                        Circle()
                                            .stroke(currentTheme.cardStroke.opacity(colorScheme == .dark ? 1 : 0.8), lineWidth: 1)
                                    )
                                    .shadow(color: currentTheme.shadow, radius: 12, x: 0, y: 6)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("앱 기능 가이드를 열거나 닫습니다.")

                    if guideCenter.isPresented {
                        GuideOverlayCard()
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(.top, 8)
                .padding(.trailing, 8)
            }
            .padding(24)

            if showWelcomeOverlay {
                welcomeOverlay
                    .transition(.opacity)
            }
        }
        .environment(\.screenTheme, currentTheme)
        .tint(currentTheme.deepAccent)
        .animation(.spring(response: 0.32, dampingFraction: 0.88), value: guideCenter.isPresented)
        .animation(.easeInOut(duration: 0.18), value: showWelcomeOverlay)
        .onAppear {
            guideCenter.presentIfNeeded()
            if !UserDefaults.standard.bool(forKey: welcomeKey) {
                showWelcomeOverlay = true
            }
        }
        .onChange(of: guideCenter.isPresented) { isPresented in
            if isPresented {
                selection = guideCenter.currentStep.screen
            }
        }
        .onChange(of: guideCenter.currentStep) { step in
            selection = step.screen
        }
    }

    private var welcomeOverlay: some View {
        GeometryReader { geometry in
            let cardWidth = max(420, min(geometry.size.width * 0.82, 1080))
            let cardHeight = max(280, min(geometry.size.height * 0.44, 420))

            ZStack {
                Color.black.opacity(0.42)
                    .ignoresSafeArea()

                VStack(spacing: 16) {
                    Text("환영합니다")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("도움이 필요하면 오른쪽 위 `?` 버튼을 눌러 주세요.")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.white.opacity(0.94))

                    Text("아무 곳이나 클릭해서 닫기")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.78))
                }
                .multilineTextAlignment(.center)
                .frame(width: cardWidth, height: cardHeight)
                .padding(.horizontal, 48)
                .padding(.vertical, 40)
                .background(
                    RoundedRectangle(cornerRadius: 40, style: .continuous)
                        .fill(Color.black.opacity(0.58))
                        .overlay(
                            RoundedRectangle(cornerRadius: 40, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                        )
                )
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            UserDefaults.standard.set(true, forKey: welcomeKey)
            showWelcomeOverlay = false
        }
    }
}
