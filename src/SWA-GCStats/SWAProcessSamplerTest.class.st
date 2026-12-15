Class {
	#name : #SWAProcessSamplerTest,
	#superclass : #TestCase,
	#instVars : [
		'sampler',
		'forked'
	],
	#category : #'SWA-GCStats-Tests'
}

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:42'
}
SWAProcessSamplerTest >> atSamplerPriority: aBlock [
	"As the sampler: nothing at 40 may slip in between the call and the tick."

	| done |
	done := Semaphore new.
	[aBlock ensure: [done signal]] forkAt: Processor timingPriority - 1.
	done wait.
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessSamplerTest >> busyFor: millis [
	| until |
	until := Time millisecondClockValue + millis.
	[Time millisecondClockValue < until] whileTrue.
	^ millis
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> fork: aBlock [
	"Below the test's priority, so it runs as soon as the test waits and not before."

	| p |
	p := aBlock forkAt: Processor activeProcess priority - 1.
	forked add: p.
	^ p
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:34'
}
SWAProcessSamplerTest >> letForkedRun [
	"A fixed wait is not enough: below priority 40 a forked process can wait that long for the CPU."

	| deadline |
	deadline := Time millisecondClockValue + 2000.
	[(forked allSatisfy: [:each | each isBlocked or: [each isTerminated]])
		or: [Time millisecondClockValue > deadline]]
			whileFalse: [(Delay forMilliseconds: 5) wait].
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> setUp [
	sampler := SWAProcessSampler new.
	forked := OrderedCollection new.
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> siteOf: aProcess [
	^ sampler nameOfMethod: (sampler laneSiteAt: (sampler laneFor: aProcess at: Time millisecondClockValue))
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> stateOf: aProcess [
	| lane |
	lane := sampler laneFor: aProcess at: Time millisecondClockValue.
	self tickAbove.
	^ SWAProcessSampler stateNameOf: (sampler laneStateAt: lane)
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> tearDown [
	forked do: [:each | each terminate].
	sampler stop.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testALateTickIsAStall [
	| until |
	sampler tick.
	until := Time millisecondClockValue + 30.
	[Time millisecondClockValue < until] whileTrue.
	sampler tick.
	self assert: 1 equals: (sampler instVarNamed: 'stallCount').
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testALongWaitIsRecordedWhenItEnds [
	| s p report |
	s := Semaphore new.
	p := self fork: [s wait].
	self letForkedRun.
	self stateOf: p.
	(Delay forMilliseconds: 40) wait.
	s signal.
	self letForkedRun.
	sampler tick.
	report := sampler report.
	self assert: (report includesSubstring: 'wait   SWAProcessSamplerTest').
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testAMutexWaitIsALock [
	| mutex p |
	mutex := Mutex new.
	self fork: [mutex critical: [(Delay forSeconds: 10) wait]].
	self letForkedRun.
	p := self fork: [mutex critical: [nil]].
	self letForkedRun.
	self assert: 'lock' equals: (self stateOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testANewProcessIsSuspended [
	| p |
	p := [nil] newProcess.
	forked add: p.
	self assert: 'suspended' equals: (self stateOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testAPlainSemaphoreIsAWait [
	| p |
	p := self fork: [Semaphore new wait].
	self letForkedRun.
	self assert: 'wait' equals: (self stateOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testARecyclableLaneIsReused [
	| first second lane |
	sampler instVarNamed: 'maxLanes' put: 1.
	sampler allocateBuffers.
	first := self fork: [nil].
	lane := sampler laneFor: first at: 0.
	self letForkedRun.
	sampler tick.
	second := self fork: [Semaphore new wait].
	self assert: lane equals: (sampler laneFor: second at: Time millisecondClockValue + 2000).
	self assert: second identical: (sampler laneProcessAt: lane).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testARunnableProcessWithoutTheCpuIsReady [
	| p |
	p := self fork: [[true] whileTrue].
	self assert: 'ready' equals: (self stateOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testASharedQueueReadIsAQueueWait [
	| p |
	p := self fork: [SharedQueue new next].
	self letForkedRun.
	self assert: 'queue' equals: (self stateOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testASleepingProcessSleeps [
	| p |
	p := self fork: [(Delay forSeconds: 10) wait].
	self letForkedRun.
	self assert: 'sleep' equals: (self stateOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:42'
}
SWAProcessSamplerTest >> testAStallDuringAWatchedCallIsFfi [
	| watch |
	watch := self watchBusy.
	sampler externalCalls: watch.
	self atSamplerPriority: [
		sampler tick.
		watch install.
		[self busyFor: 30] ensure: [watch uninstall].
		sampler tick].
	self assert: 2 equals: (sampler causeAt: (sampler slotOf: sampler total)).
	self assert: (sampler report includesSubstring: 'FFI  gc ').
	self assert: (sampler report includesSubstring: 'SWAProcessSamplerTest>>busyFor:').
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:26'
}
SWAProcessSamplerTest >> testAStallWithoutAWatchedCallIsNotFfi [
	"At priority 79 the busy loop leaves only woken sleepers ready, which reads as idle; in a run only the sampler sits there."

	sampler externalCalls: self watchBusy.
	self atSamplerPriority: [
		sampler tick.
		self busyFor: 30.
		sampler tick].
	self assert: (#(4 5) includes: (sampler causeAt: (sampler slotOf: sampler total))).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testATerminatedProcessIsGoneAndItsContextForgotten [
	| p lane |
	p := self fork: [Semaphore new wait].
	self letForkedRun.
	lane := sampler laneFor: p at: Time millisecondClockValue.
	sampler tick.
	self assert: ((sampler instVarNamed: 'laneLastContext') at: lane) notNil.
	p terminate.
	sampler tick.
	self assert: 'gone' equals: (SWAProcessSampler stateNameOf: (sampler laneStateAt: lane)).
	self assert: ((sampler instVarNamed: 'laneLastContext') at: lane) isNil.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessSamplerTest >> testAWatchedCallIsTimedAndAnswersItsResult [
	| watch w |
	watch := self watchBusy.
	watch install.
	[self assert: 20 equals: (self busyFor: 20)] ensure: [watch uninstall].
	w := (self watchBusy) wrappers first.
	self deny: ((SWAProcessSamplerTest >> #busyFor:) isKindOf: SWAMethodWrapper).
	self assert: 1 equals: (watch instVarNamed: 'count').
	self assert: (watch millisAt: 1) >= 19.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessSamplerTest >> testDroppingGoneLanesFreesThem [
	| p lane |
	p := self fork: [nil].
	lane := sampler laneFor: p at: Time millisecondClockValue.
	self letForkedRun.
	sampler tick.
	self assert: 1 equals: sampler goneLaneCount.
	self assert: 1 equals: sampler forgetGoneLanes.
	self assert: (sampler laneProcessAt: lane) isNil.
	self assert: 0 equals: sampler goneLaneCount.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessSamplerTest >> testHiddenPatternsAndEndedProcessesAreNotShown [
	| saved savedEnded morph named ended lanes |
	saved := SWAProcessLanesMorph hiddenLanePatterns.
	savedEnded := SWAProcessLanesMorph hideEndedLanes.
	[SWAProcessLanesMorph hiddenLanePatterns: 'xyz*, other'; hideEndedLanes: true.
	morph := SWAProcessLanesMorph new.
	named := self fork: [Semaphore new wait].
	named name: 'xyz test process'.
	ended := self fork: [nil].
	self letForkedRun.
	morph sampler laneFor: named at: Time millisecondClockValue.
	(morph sampler instVarNamed: 'laneSince') atAllPut: Time millisecondClockValue - 5000.
	morph sampler laneFor: ended at: Time millisecondClockValue - 5000.
	morph sampler tick.
	(morph sampler instVarNamed: 'laneSince') atAllPut: Time millisecondClockValue - 5000.
	lanes := morph computeLaneOrder collect: [:lane | morph sampler laneProcessAt: lane].
	self deny: (lanes includes: named).
	self deny: (lanes includes: ended)]
		ensure: [
			SWAProcessLanesMorph hiddenLanePatterns: saved; hideEndedLanes: savedEnded.
			morph ifNotNil: [morph sampler stop]]
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testStopForgetsWaitingContexts [
	| p |
	p := self fork: [Semaphore new wait].
	self letForkedRun.
	self stateOf: p.
	sampler stop.
	self assert: ((sampler instVarNamed: 'laneLastContext') allSatisfy: [:each | each isNil]).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:41'
}
SWAProcessSamplerTest >> testTheDefaultWatchSelectsTerminalSqliteAndFilePrimitives [
	| watch kinds |
	watch := SWAExternalCallWatch new.
	watch watchDefault.
	kinds := (watch wrappers collect: [:each | each kind]) asBag.
	self assert: (kinds occurrencesOf: #file) >= 15.
	self assert: (kinds occurrencesOf: #ffi) >= 40.
	self deny: watch isInstalled.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testTheRecorderRunsAndStops [
	sampler start.
	(Delay forMilliseconds: 100) wait.
	self assert: sampler isRunning.
	self assert: sampler total > 5.
	sampler stop.
	self deny: sampler isRunning.
	self assert: sampler lastError isNil.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testTheRingWrapsAround [
	sampler := SWAProcessSampler new.
	sampler instVarNamed: 'capacity' put: 4.
	sampler allocateBuffers.
	10 timesRepeat: [sampler tick].
	self assert: 10 equals: sampler total.
	self assert: 7 equals: sampler oldestSampleNumber.
	self assert: 7 equals: (sampler firstSampleAtOrAfter: 0).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testTheSiteIsTheFirstFrameOutsideTheWaitingMachinery [
	| p |
	p := self fork: [self waitForever].
	self letForkedRun.
	self stateOf: p.
	self assert: 'SWAProcessSamplerTest>>waitForever' equals: (self siteOf: p).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> testTheViewPaintsWithoutAWorld [
	| morph p |
	morph := SWAProcessLanesMorph new.
	p := self fork: [Semaphore new wait].
	self letForkedRun.
	morph sampler laneFor: p at: Time millisecondClockValue.
	3 timesRepeat: [morph sampler tick].
	morph repaintAll; step.
	self deny: morph sampler isRunning.
	self assert: (morph laneAtPoint: morph topLeft + (10 @ (morph laneTop: 1))) notNil.
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> tickAbove [
	"As the sampler does: preempting the test, so the test is what was running."

	[sampler tick] forkAt: Processor activeProcess priority + 1.
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessSamplerTest >> waitForever [
	(Delay forSeconds: 10) wait.
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessSamplerTest >> watchBusy [
	| watch |
	watch := SWAExternalCallWatch new.
	watch watch: SWAProcessSamplerTest selector: #busyFor: kind: #ffi.
	^ watch
]
