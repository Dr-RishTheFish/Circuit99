import SwiftUI
import Circuit99Engine

struct RootView: View {
    let persistenceController: PersistenceController
    let progressionStore: ProgressionStore
    let coordinator: NavigationCoordinator
    let feedbackService: FeedbackService
    let forceReduceMotion: Bool

    private let engine: DCChallengeEngine
    private let reducer: ChallengeSessionReducer

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var activeSession: ChallengeSessionState?
    @State private var sessionLaunchError: String?
    @State private var isShowingResetStoreAlert = false

    init(
        persistenceController: PersistenceController,
        progressionStore: ProgressionStore,
        coordinator: NavigationCoordinator,
        feedbackService: FeedbackService,
        forceReduceMotion: Bool = false
    ) {
        self.persistenceController = persistenceController
        self.progressionStore = progressionStore
        self.coordinator = coordinator
        self.feedbackService = feedbackService
        self.forceReduceMotion = forceReduceMotion

        let engine = DCChallengeEngine()
        self.engine = engine
        self.reducer = ChallengeSessionReducer(engine: engine)
    }

    private var effectiveReduceMotion: Bool {
        forceReduceMotion || MotionPreference.shouldReduceMotion(
            settings: progressionStore.settings,
            environmentReduceMotion: systemReduceMotion
        )
    }

    private var activeChallengeKey: ChallengeRouteLoadKey? {
        guard case .challenge(let floorID) = coordinator.route else {
            return nil
        }
        return ChallengeRouteLoadKey(
            floorID: floorID,
            replayNonce: coordinator.activeChallengeReplayNonce,
            isReplay: coordinator.isReplayLaunch
        )
    }

    private var timerTaskKey: ChallengeTimerKey {
        let isOnChallenge: Bool
        if case .challenge = coordinator.route {
            isOnChallenge = true
        } else {
            isOnChallenge = false
        }
        let shouldRun = isOnChallenge
            && scenePhase == .active
            && coordinator.activeModal == nil
            && (activeSession?.isCompleted == false)
            && (activeSession?.isTimerRunning == true)

        return ChallengeTimerKey(
            isRunning: shouldRun,
            floorID: activeSession?.instance.floorID ?? 0,
            seed: activeSession?.instance.seed ?? 0
        )
    }

    var body: some View {
        @Bindable var bindableCoordinator = coordinator

        ZStack {
            currentRouteView

            if let error = persistenceController.persistenceError,
               !persistenceController.isUsingTemporaryFallback {
                persistenceRecoveryOverlay(error: error)
                    .transition(.opacity)
            }
        }
        .sheet(item: $bindableCoordinator.activeModal) { modal in
            modalContent(for: modal)
                .preferredColorScheme(.dark)
        }
        .task(id: activeChallengeKey) {
            guard let key = activeChallengeKey else { return }
            ensureSessionLoaded(for: key)
        }
        .task(id: timerTaskKey) {
            guard timerTaskKey.isRunning else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                if let current = activeSession, !current.isCompleted, current.isTimerRunning {
                    activeSession = reducer.reduce(current, action: .tick(1.0))
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhaseChange(newPhase)
        }
        .onChange(of: coordinator.activeModal) { _, newModal in
            handleModalTimerSync(newModal)
        }
        .alert("Reset Local Data?", isPresented: $isShowingResetStoreAlert) {
            Button("Reset Local Data", role: .destructive) {
                persistenceController.userConfirmedResetStore()
                progressionStore.attach(modelContext: persistenceController.mainContext)
                feedbackService.updateSettings(progressionStore.settings)
                activeSession = nil
                coordinator.returnToElevator(reduceMotion: effectiveReduceMotion)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes unreadable local save files and initializes a clean tower on this device.")
        }
    }

    @ViewBuilder
    private var currentRouteView: some View {
        switch coordinator.route {
        case .elevator:
            ElevatorView(
                currentFloorID: progressionStore.progression.currentTargetFloorID,
                floorsDiscoveredCount: progressionStore.progression.floorsDiscoveredCount,
                isWorkshopCompleted: progressionStore.progression.isWorkshopCompleted,
                doorProgress: coordinator.doorProgress,
                isTransitioning: coordinator.isTransitioning,
                reduceMotion: effectiveReduceMotion,
                statusNotice: combinedElevatorNotice,
                onAscend: {
                    let started = coordinator.ascendFromElevator(
                        descriptors: engine.floorDescriptors(),
                        progression: progressionStore.progression,
                        reduceMotion: effectiveReduceMotion
                    )
                    if started {
                        feedbackService.trigger(.elevatorAscend)
                    } else {
                        feedbackService.trigger(.diagnosticWarning)
                    }
                },
                onOpenDirectory: {
                    coordinator.openDirectory()
                },
                onOpenSettings: {
                    coordinator.openSettings()
                }
            )

        case .challenge(let floorID):
            if let session = activeSession, session.instance.floorID == floorID {
                let preview = engine.evaluatePreview(
                    for: session.instance,
                    workingState: session.workingState,
                    stageIndex: session.currentStageIndex
                )

                ChallengeView(
                    session: session,
                    preview: preview,
                    showTimer: progressionStore.settings.showTimer,
                    reduceMotion: effectiveReduceMotion,
                    onSliderChange: { componentID, newValue in
                        handleSliderChange(componentID: componentID, newValue: newValue)
                    },
                    onSubmit: {
                        handleSubmit()
                    },
                    onToggleHintDrawer: {
                        guard let current = activeSession else { return }
                        activeSession = reducer.reduce(current, action: .toggleHintDrawer)
                    },
                    onRevealNextHint: {
                        handleRevealNextHint()
                    },
                    onApplyAssistedSolution: {
                        guard let current = activeSession else { return }
                        activeSession = reducer.reduce(current, action: .applyAssistedSolution)
                        feedbackService.trigger(.partAssign)
                    },
                    onRestart: {
                        handleRestartChallenge()
                    },
                    onReturnToElevator: {
                        handleExitChallengeToElevator()
                    },
                    onSelectSlot: { componentID in
                        handleSelectSlot(componentID)
                    },
                    onAssignSlotOption: { componentID, option in
                        handleAssignSlotOption(componentID: componentID, option: option)
                    },
                    onNumericalInputChange: { updatedInput in
                        handleNumericalInputChange(updatedInput)
                    },
                    onKeyTapFeedback: {
                        feedbackService.trigger(.keypadKey)
                    }
                )
                .id(coordinator.activeChallengeReplayNonce)
            } else {
                challengeLoadingFallback(floorID: floorID)
            }

        case .completion(let context):
            let nextDescriptor = FloorCatalog.descriptor(for: context.floorID + 1)
            CompletionView(
                floorID: context.floorID,
                topicTitle: context.topicTitle,
                stars: context.stars,
                isAssisted: context.isAssisted,
                workedSolution: context.workedSolution,
                nextFloorAvailableInBuild: nextDescriptor?.isAvailableInCurrentBuild ?? false,
                nextFloorUnlockedNotice: coordinator.completionNotice,
                onNextFloor: {
                    _ = coordinator.nextFloor(
                        from: context.floorID,
                        descriptors: engine.floorDescriptors(),
                        progression: progressionStore.progression,
                        reduceMotion: effectiveReduceMotion
                    )
                },
                onReplay: {
                    activeSession = nil
                    coordinator.replayFloor(context.floorID)
                },
                onReturnToElevator: {
                    feedbackService.trigger(.elevatorReturn)
                    coordinator.returnToElevator(reduceMotion: effectiveReduceMotion)
                }
            )

        case .workshopComplete:
            WorkshopCompleteView(
                floorsClearedCount: progressionStore.progression.floorsDiscoveredCount,
                totalBestStars: progressionStore.progression.totalStars,
                maxStars: ProgressionState.prototypePlayableCap * 3,
                conceptSummaries: Self.workshopConceptSummaries,
                onReturnToElevator: {
                    feedbackService.trigger(.elevatorReturn)
                    coordinator.returnToElevator(reduceMotion: effectiveReduceMotion)
                },
                onOpenDirectory: {
                    feedbackService.trigger(.elevatorReturn)
                    coordinator.returnToElevator(reduceMotion: true)
                    Task { @MainActor in
                        await coordinator.waitForPendingTransition()
                        coordinator.openDirectory()
                    }
                }
            )
        }
    }

    @ViewBuilder
    private func modalContent(for modal: ActiveModal) -> some View {
        switch modal {
        case .directory:
            DirectorySheetView(
                progression: progressionStore.progression,
                descriptors: engine.floorDescriptors(),
                inlineNotice: coordinator.directoryNotice,
                onSelectFloor: { floorID in
                    let launched = coordinator.launchFloor(
                        floorID,
                        descriptors: engine.floorDescriptors(),
                        progression: progressionStore.progression,
                        reduceMotion: effectiveReduceMotion
                    )
                    if launched {
                        feedbackService.trigger(.elevatorAscend)
                    } else {
                        feedbackService.trigger(.diagnosticWarning)
                    }
                },
                onClose: {
                    coordinator.dismissModal()
                }
            )

        case .settings:
            SettingsSheetView(
                settings: progressionStore.settings,
                onUpdate: { updated in
                    progressionStore.updateSettings(updated)
                    feedbackService.updateSettings(updated)
                },
                onResetProgress: {
                    progressionStore.resetAllProgress()
                    activeSession = nil
                    coordinator.dismissModal()
                    coordinator.returnToElevator(reduceMotion: effectiveReduceMotion)
                },
                onClose: {
                    coordinator.dismissModal()
                }
            )
        }
    }

    private var combinedElevatorNotice: String? {
        if let notice = coordinator.elevatorNotice, !notice.isEmpty {
            return notice
        }
        if persistenceController.isUsingTemporaryFallback {
            return "Read-only temporary session active; disk save data was preserved."
        }
        return nil
    }

    @ViewBuilder
    private func challengeLoadingFallback(floorID: Int) -> some View {
        ZStack {
            CircuitBackdropView(kind: .gameplay)

            if let errorMessage = sessionLaunchError {
                VStack(spacing: ThemeTokens.spacingMD) {
                    DiagnosticBannerView(message: errorMessage, severity: .warning)
                    Button("RETURN TO ELEVATOR") {
                        sessionLaunchError = nil
                        coordinator.returnToElevator(reduceMotion: effectiveReduceMotion)
                    }
                    .buttonStyle(SecondaryBrassButtonStyle(showsBorder: true))
                }
                .padding(.horizontal, ThemeTokens.outerPadding)
            }
        }
    }

    @ViewBuilder
    private func persistenceRecoveryOverlay(error: PersistenceInitError) -> some View {
        ZStack {
            CircuitBackdropView(kind: .elevator)

            VStack(spacing: ThemeTokens.spacingLG) {
                VStack(spacing: ThemeTokens.spacingXS) {
                    Text("LOCAL STORAGE")
                        .circuitTypography(.headerLabel, weight: .medium)
                        .foregroundStyle(ThemeTokens.mutedBrass)

                    Text("Save Data Unavailable")
                        .circuitTypography(.displayTitle)
                        .foregroundStyle(ThemeTokens.cream)
                        .multilineTextAlignment(.center)
                }

                DiagnosticBannerView(
                    message: error.localizedDescription,
                    severity: .warning
                )

                Text("Your existing save file has not been modified or deleted.")
                    .circuitTypography(.subheadline)
                    .foregroundStyle(ThemeTokens.secondaryText)
                    .multilineTextAlignment(.center)

                VStack(spacing: ThemeTokens.spacingSM) {
                    Button {
                        persistenceController.retryLoad()
                        if let context = persistenceController.mainContext {
                            progressionStore.attach(modelContext: context)
                            feedbackService.updateSettings(progressionStore.settings)
                        }
                    } label: {
                        Text("Retry")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryActionButtonStyle())
                    .accessibilityIdentifier("recovery.retryButton")

                    Button {
                        persistenceController.useTemporaryInMemoryFallback()
                        if let context = persistenceController.mainContext {
                            progressionStore.attach(modelContext: context)
                            feedbackService.updateSettings(progressionStore.settings)
                        }
                    } label: {
                        Text("Continue Read-Only")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryBrassButtonStyle(showsBorder: true))
                    .accessibilityIdentifier("recovery.readOnlyButton")

                    Button {
                        isShowingResetStoreAlert = true
                    } label: {
                        Text("Reset Local Data")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryBrassButtonStyle(tintColor: ThemeTokens.displayAmber))
                    .accessibilityIdentifier("recovery.resetButton")
                }
            }
            .padding(.horizontal, ThemeTokens.outerPadding)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recovery.overlay")
    }

    private func ensureSessionLoaded(for key: ChallengeRouteLoadKey) {
        if let existing = activeSession,
           existing.instance.floorID == key.floorID,
           !key.isReplay {
            return
        }

        sessionLaunchError = nil

        do {
            if key.isReplay {
                let canonical = try engine.makeChallenge(
                    floorID: key.floorID,
                    seed: nil,
                    preferCanonical: true
                )
                if let distinct = makeDistinctSeededInstance(
                    floorID: key.floorID,
                    previousInstance: canonical,
                    additionalExcludedSeeds: [canonical.seed]
                ) {
                    activeSession = ChallengeSessionState(instance: distinct)
                    return
                }
                let freshSeed = nextDistinctSeed(excluding: [canonical.seed])
                let instance = try engine.makeChallenge(
                    floorID: key.floorID,
                    seed: freshSeed,
                    preferCanonical: false
                )
                activeSession = ChallengeSessionState(instance: instance)
                return
            }

            if let snapshot = progressionStore.activeSnapshot(forFloor: key.floorID) {
                let instance = try engine.makeChallenge(
                    floorID: key.floorID,
                    seed: snapshot.seed,
                    preferCanonical: snapshot.isCanonical
                )
                if instance.generatorVersion == snapshot.generatorVersion {
                    activeSession = ChallengeSessionState(snapshot: snapshot, instance: instance)
                    return
                }
            }

            let instance = try engine.makeChallenge(
                floorID: key.floorID,
                seed: nil,
                preferCanonical: true
            )
            activeSession = ChallengeSessionState(instance: instance)
        } catch {
            sessionLaunchError = "Floor \(String(format: "%02d", key.floorID)) could not be loaded."
            activeSession = nil
        }
    }

    private func handleSliderChange(componentID: ComponentID, newValue: Double) {
        guard let current = activeSession, !current.isCompleted else { return }

        let previousOhms = currentResistorOhms(for: componentID, in: current)
        let updated = reducer.reduce(
            current,
            action: .interact(.setResistorValue(componentID: componentID, ohms: newValue))
        )
        let nextOhms = currentResistorOhms(for: componentID, in: updated)

        activeSession = updated

        if let prev = previousOhms, let next = nextOhms {
            if abs(prev - next) > 1e-9 {
                feedbackService.trigger(.sliderStep)
            }
        } else if previousOhms != nextOhms {
            feedbackService.trigger(.sliderStep)
        }
    }

    private func handleSelectSlot(_ componentID: ComponentID?) {
        guard let current = activeSession, !current.isCompleted else { return }
        activeSession = reducer.reduce(
            current,
            action: .interact(.selectSlot(componentID: componentID))
        )
        if componentID != nil {
            feedbackService.trigger(.slotSelect)
        }
    }

    private func handleAssignSlotOption(componentID: ComponentID, option: SlotPartOption) {
        guard let current = activeSession, !current.isCompleted else { return }
        activeSession = reducer.reduce(
            current,
            action: .interact(.assignSlotOption(componentID: componentID, option: option))
        )
        feedbackService.trigger(.partAssign)
    }

    private func handleNumericalInputChange(_ updatedInput: String) {
        guard let current = activeSession, !current.isCompleted else { return }
        activeSession = reducer.reduce(
            current,
            action: .interact(.setNumericalInput(updatedInput))
        )
    }

    private func currentResistorOhms(for componentID: ComponentID, in session: ChallengeSessionState) -> Double? {
        if let override = session.workingState.componentOverrides[componentID],
           case .resistor(let ohms) = override.kind {
            return ohms
        }
        if let base = session.instance.baseGraph.component(id: componentID),
           case .resistor(let ohms) = base.kind {
            return ohms
        }
        return nil
    }

    private func handleSubmit() {
        guard let current = activeSession, !current.isCompleted, !coordinator.isTransitioning else {
            return
        }

        let updated = reducer.reduce(current, action: .submit)
        activeSession = updated

        if updated.isCompleted, let stars = updated.earnedStars {
            progressionStore.recordCompletion(session: updated, earnedStars: stars)
            let event: FeedbackEvent = updated.instance.floorID >= ProgressionState.prototypePlayableCap
                ? .workshopCompleted
                : .challengeCleared
            feedbackService.trigger(event)

            let solution = updated.resolvedWorkedSolution ?? updated.instance.workedSolution
            let floorID = updated.instance.floorID
            let topicTitle = updated.instance.topicTitle
            let isAssisted = updated.isAssisted

            activeSession = nil
            coordinator.completeChallenge(
                floorID: floorID,
                topicTitle: topicTitle,
                stars: stars,
                isAssisted: isAssisted,
                workedSolution: solution
            )
        } else if updated.currentStageIndex > current.currentStageIndex {
            feedbackService.trigger(.partAssign)
        } else if updated.lastFeedback != nil {
            feedbackService.trigger(.diagnosticWarning)
        }
    }

    private func handleRevealNextHint() {
        guard let current = activeSession else { return }
        let previousTier = current.highestHintTierRevealed
        let updated = reducer.reduce(current, action: .revealNextHint)
        activeSession = updated
        if updated.highestHintTierRevealed > previousTier {
            feedbackService.trigger(.hintReveal)
        }
    }

    private func handleRestartChallenge() {
        guard let current = activeSession else { return }
        let floorID = current.instance.floorID
        progressionStore.clearActiveSnapshot(forFloor: floorID)

        let freshInstance = makeDistinctSeededInstance(
            floorID: floorID,
            previousInstance: current.instance
        )
        if let freshInstance {
            activeSession = ChallengeSessionState(instance: freshInstance)
            feedbackService.trigger(.slotSelect)
        }
    }

    private func handleExitChallengeToElevator() {
        if let current = activeSession, !current.isCompleted {
            let paused = reducer.reduce(current, action: .pauseTimer)
            progressionStore.saveActiveSnapshot(paused.makeSnapshot())
        }
        activeSession = nil
        feedbackService.trigger(.elevatorReturn)
        coordinator.returnToElevator(reduceMotion: effectiveReduceMotion)
    }

    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        guard let current = activeSession, !current.isCompleted else { return }

        switch newPhase {
        case .inactive, .background:
            let paused = reducer.reduce(current, action: .pauseTimer)
            activeSession = paused
            progressionStore.saveActiveSnapshot(paused.makeSnapshot())
        case .active:
            if case .challenge = coordinator.route, coordinator.activeModal == nil {
                activeSession = reducer.reduce(current, action: .resumeTimer)
            }
        @unknown default:
            break
        }
    }

    private func handleModalTimerSync(_ newModal: ActiveModal?) {
        guard let current = activeSession, !current.isCompleted else { return }
        if newModal != nil {
            activeSession = reducer.reduce(current, action: .pauseTimer)
        } else if scenePhase == .active, case .challenge = coordinator.route {
            activeSession = reducer.reduce(current, action: .resumeTimer)
        }
    }

    private func makeDistinctSeededInstance(
        floorID: Int,
        previousInstance: ChallengeInstance,
        additionalExcludedSeeds: Set<UInt64> = []
    ) -> ChallengeInstance? {
        var excluded = additionalExcludedSeeds
        excluded.insert(previousInstance.seed)
        if let canonicalSeed = (try? engine.makeChallenge(
            floorID: floorID,
            seed: nil,
            preferCanonical: true
        ))?.seed {
            excluded.insert(canonicalSeed)
        }

        for _ in 0..<12 {
            let candidateSeed = nextDistinctSeed(excluding: excluded)
            excluded.insert(candidateSeed)
            if let candidate = try? engine.makeChallenge(
                floorID: floorID,
                seed: candidateSeed,
                preferCanonical: false
            ),
            candidate.workedSolution.substitution != previousInstance.workedSolution.substitution
                || candidate.baseGraph != previousInstance.baseGraph
                || candidate.stages.map(\.objectiveText) != previousInstance.stages.map(\.objectiveText) {
                return candidate
            }
        }
        let fallbackSeed = nextDistinctSeed(excluding: excluded)
        return try? engine.makeChallenge(floorID: floorID, seed: fallbackSeed, preferCanonical: false)
    }

    private func nextDistinctSeed(excluding excludedSeeds: Set<UInt64>) -> UInt64 {
        var candidate = UInt64.random(in: 1...UInt64.max)
        while excludedSeeds.contains(candidate) || candidate == 0 {
            candidate = UInt64.random(in: 1...UInt64.max)
        }
        return candidate
    }

    private static let workshopConceptSummaries: [(floorID: Int, topic: String, formula: String)] = {
        let formulas: [Int: String] = [
            1: "V = IR",
            2: "R_eq = R₁ + R₂",
            3: "1/R_eq = 1/R₁ + 1/R₂",
            4: "P = V² / R",
            5: "V_out = V_in·R₂/(R₁+R₂)",
            6: "∑ I_in = ∑ I_out",
            7: "∑ ΔV = 0",
            8: "R_eq = R₁ + (R₂ ∥ R₃)",
            9: "Fault Isolation",
            10: "3-Stage Bus"
        ]
        return (1...ProgressionState.prototypePlayableCap).compactMap { floorID in
            guard let descriptor = FloorCatalog.descriptor(for: floorID),
                  let formula = formulas[floorID] else {
                return nil
            }
            return (floorID: floorID, topic: descriptor.topic, formula: formula)
        }
    }()
}

private struct ChallengeRouteLoadKey: Equatable {
    let floorID: Int
    let replayNonce: Int
    let isReplay: Bool
}

private struct ChallengeTimerKey: Equatable {
    let isRunning: Bool
    let floorID: Int
    let seed: UInt64
}
