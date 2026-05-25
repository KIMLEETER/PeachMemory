import SwiftUI

enum AppScreen: Hashable {
    case dashboard
    case library
    case quiz
    case notebook
    case settings
}

struct RootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var guideCenter: GuideCenter
    @State private var selection: AppScreen = .dashboard
    @State private var showWelcomeOverlay = false

    private let welcomeKey = "PeachMemory.dismissedWelcomeOverlay.v3"

    private func rootPadding(usesCompactLayout: Bool) -> CGFloat {
        usesCompactLayout ? 12 : 24
    }

    private func showsFloatingGuideButton(usesCompactLayout: Bool) -> Bool {
        #if os(iOS)
        !usesCompactLayout
        #else
        true
        #endif
    }

    var body: some View {
        let currentTheme = selection.screenTheme(for: colorScheme)

        GeometryReader { geometry in
            let usesNarrowLayout = geometry.size.width < 900
            let usesCompactLayout = horizontalSizeClass == .compact || usesNarrowLayout
            let shouldShowFloatingGuideButton = showsFloatingGuideButton(usesCompactLayout: usesCompactLayout)

            ZStack {
                currentTheme.backgroundGradient
                    .ignoresSafeArea()
                    .onTapGesture {
                        PlatformSupport.dismissKeyboard()
                    }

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
                    .background(currentTheme.backgroundGradient.ignoresSafeArea())
                    .peachTabBarBackground(currentTheme)

                    VStack(alignment: .trailing, spacing: 12) {
                        if shouldShowFloatingGuideButton {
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
                            .platformHelp("앱 기능 가이드를 열거나 닫습니다.")
                        }

                        if guideCenter.isPresented {
                            GuideOverlayCard()
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .padding(.top, 8)
                    .padding(.trailing, 8)
                }
                .padding(rootPadding(usesCompactLayout: usesCompactLayout))

                if showWelcomeOverlay {
                    welcomeOverlay(showsFloatingGuideButton: shouldShowFloatingGuideButton)
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.usesNarrowLayout, usesNarrowLayout)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.screenTheme, currentTheme)
        .tint(currentTheme.deepAccent)
        .peachKeyboardDoneButton()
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

    private func welcomeOverlay(showsFloatingGuideButton: Bool) -> some View {
        GeometryReader { geometry in
            let horizontalPadding = min(max(geometry.size.width * 0.08, 24), 72)
            let contentWidth = min(max(geometry.size.width - horizontalPadding * 2, 260), 640)

            ZStack {
                Color.black.opacity(0.56)
                    .ignoresSafeArea()

                VStack(spacing: 16) {
                    Text("환영합니다")
                        .font(.system(size: geometry.size.width < 420 ? 30 : 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text(showsFloatingGuideButton ? "도움이 필요하면 오른쪽 위 ? 버튼을 눌러 주세요." : "도움이 필요하면 설정에서 가이드를 다시 볼 수 있어요.")
                        .font(.system(size: geometry.size.width < 420 ? 17 : 21, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.94))

                    Text("아무 곳이나 클릭해서 닫기")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                }
                .multilineTextAlignment(.center)
                .frame(width: contentWidth)
                .padding(.horizontal, horizontalPadding)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            UserDefaults.standard.set(true, forKey: welcomeKey)
            showWelcomeOverlay = false
        }
    }
}
