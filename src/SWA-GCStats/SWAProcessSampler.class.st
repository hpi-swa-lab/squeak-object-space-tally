"
Records, every few milliseconds, what each Squeak process is doing: running, runnable but not getting the CPU, sleeping, or blocked on a lock, a socket, a queue or another semaphore. Its own lateness is the VM stall, since FFI and file primitives stop every process at once.

Runs at timingPriority - 1, so nothing it measures can starve it. All buffers are rings allocated in #initialize; a tick reads the scheduler and writes into them.

State codes: 1 run, 2 ready, 3 sleep, 4 lock, 5 socket, 6 queue, 7 wait, 8 suspended, 9 gone, 0 no process.
"
Class {
	#name : #SWAProcessSampler,
	#superclass : #Object,
	#instVars : [
		'periodMillis',
		'capacity',
		'maxLanes',
		'process',
		'running',
		'delay',
		'lastError',
		'total',
		'ticks',
		'states',
		'onCpu',
		'lateness',
		'gcMillis',
		'queueDepths',
		'lanes',
		'laneIndex',
		'laneLabels',
		'laneState',
		'laneSince',
		'laneIntervalSite',
		'laneLastContext',
		'laneLastPc',
		'laneKind',
		'laneSite',
		'laneGeneration',
		'intervalCapacity',
		'intervalCount',
		'intervalLane',
		'intervalState',
		'intervalStart',
		'intervalEnd',
		'intervalSite',
		'intervalLabel',
		'stallCapacity',
		'stallCount',
		'stallTime',
		'stallMillis',
		'stallGc',
		'stallLabel',
		'stallSite',
		'lastTick',
		'lastGcTotal',
		'selfMicros',
		'maxSelfMicros',
		'startMillis',
		'minIntervalMillis',
		'stallThresholdMillis',
		'waitClasses',
		'sleepClasses',
		'lockClasses',
		'queueClasses',
		'socketClasses',
		'eventQueue',
		'deferredUIMessages',
		'externalCalls',
		'stallCause',
		'stallCall',
		'slotCause',
		'frameCounts'
	],
	#category : #'SWA-GCStats',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #class,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAProcessSampler class >> causeNames [
	^ #('GC' 'FFI' 'file' 'unknown' 'idle' 'BitBlt' 'GL')
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler class >> running [
	"Answers a recording sampler; there is no registry, so an MCP session finds it here."

	^ self allInstances detect: [:each | each isRunning] ifNone: [nil]
]

{
	#category : #class,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler class >> stateNameOf: aCode [
	aCode = 0 ifTrue: [^ '-'].
	^ self stateNames at: aCode
]

{
	#category : #class,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler class >> stateNames [
	^ #('run' 'ready' 'sleep' 'lock' 'socket' 'queue' 'wait' 'suspended' 'gone')
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler class >> stopAll [
	self allInstances do: [:each | each stop].
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> addLane: aProcess at: now [
	| lane |
	lane := lanes indexOf: nil.
	lane = 0 ifTrue: [lane := self reusableLaneAt: now].
	lane = 0 ifTrue: [^ 0].
	(lanes at: lane) ifNotNil: [:old |
		laneIndex removeKey: old ifAbsent: nil.
		self clearLane: lane].
	lanes at: lane put: aProcess.
	laneIndex at: aProcess put: lane.
	laneLabels at: lane put: (self labelFor: aProcess).
	laneState at: lane put: 0.
	laneSince at: lane put: now.
	laneIntervalSite at: lane put: nil.
	laneLastContext at: lane put: nil.
	laneLastPc at: lane put: nil.
	laneGeneration := laneGeneration + 1.
	^ lane
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:46'
}
SWAProcessSampler >> allocateBuffers [
	total := 0.
	ticks := Array new: capacity withAll: 0.
	lateness := Array new: capacity withAll: 0.
	gcMillis := Array new: capacity withAll: 0.
	frameCounts := Array new: capacity withAll: 0.
	queueDepths := Array new: capacity * 3 withAll: 0.
	onCpu := ByteArray new: capacity.
	slotCause := ByteArray new: capacity.
	states := ByteArray new: capacity * maxLanes.
	lanes := Array new: maxLanes.
	laneIndex := IdentityDictionary new: maxLanes * 2.
	laneLabels := Array new: maxLanes.
	laneState := ByteArray new: maxLanes.
	laneSince := Array new: maxLanes withAll: 0.
	laneIntervalSite := Array new: maxLanes.
	laneLastContext := Array new: maxLanes.
	laneLastPc := Array new: maxLanes.
	laneKind := ByteArray new: maxLanes.
	laneSite := Array new: maxLanes.
	laneGeneration := 0.
	intervalCount := 0.
	intervalLane := ByteArray new: intervalCapacity.
	intervalState := ByteArray new: intervalCapacity.
	intervalStart := Array new: intervalCapacity withAll: 0.
	intervalEnd := Array new: intervalCapacity withAll: 0.
	intervalSite := Array new: intervalCapacity.
	intervalLabel := Array new: intervalCapacity.
	stallCount := 0.
	stallTime := Array new: stallCapacity withAll: 0.
	stallMillis := Array new: stallCapacity withAll: 0.
	stallGc := Array new: stallCapacity withAll: 0.
	stallLabel := Array new: stallCapacity.
	stallSite := Array new: stallCapacity.
	stallCause := ByteArray new: stallCapacity.
	stallCall := Array new: stallCapacity.
	selfMicros := 0.
	maxSelfMicros := 0.
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> blockedKindOf: aProcess lane: lane [
	"A process still blocked in the same context at the same pc keeps its classification; only a new wait walks the stack."

	| ctx |
	ctx := aProcess suspendedContext.
	(ctx == (laneLastContext at: lane) and: [ctx pc = (laneLastPc at: lane)])
		ifTrue: [^ laneKind at: lane].
	laneLastContext at: lane put: ctx.
	laneLastPc at: lane put: ctx pc.
	self classifyWait: ctx lane: lane.
	^ laneKind at: lane
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> cacheQueues [
	eventQueue := Sensor instVarNamed: 'eventQueue'.
	deferredUIMessages := WorldState classPool at: #DeferredUIMessages ifAbsent: [nil].
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> capacity [
	^ capacity
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessSampler >> causeAt: slot [
	"0 no stall, 1 GC, 2 FFI, 3 file, 4 unknown."

	^ slotCause at: slot
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> classifyWait: aContext lane: lane [
	"The kind comes from the innermost frame that decides it; the site is the first frame outside the waiting machinery."

	| ctx kind site depth cls method |
	ctx := aContext.
	kind := 7.
	depth := 0.
	[ctx notNil and: [site isNil and: [depth < 24]]] whileTrue: [
		method := ctx method method.
		cls := method methodClass.
		(lockClasses includes: cls)
			ifTrue: [kind = 7 ifTrue: [kind := 4]]
			ifFalse: [
				(cls == Semaphore and: [method selector == #critical:])
					ifTrue: [kind = 7 ifTrue: [kind := 4]]
					ifFalse: [
						(socketClasses includes: cls)
							ifTrue: [(kind = 7 or: [kind = 3]) ifTrue: [kind := 5]]
							ifFalse: [
								(queueClasses includes: cls)
									ifTrue: [kind = 7 ifTrue: [kind := 6]]
									ifFalse: [
										(sleepClasses includes: cls)
											ifTrue: [kind = 7 ifTrue: [kind := 3]]
											ifFalse: [(waitClasses includes: cls) ifFalse: [site := method]]]]]].
		ctx := ctx sender.
		depth := depth + 1].
	laneKind at: lane put: kind.
	laneSite at: lane put: site.
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> clearLane: lane [
	lane to: states size by: maxLanes do: [:i | states at: i put: 0].
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> collectWaitClasses [
	"Matched by identity on each frame's method class; subclasses must be listed themselves."

	| named |
	named := [:names | (names collect: [:each | Smalltalk classNamed: each]) reject: [:each | each isNil]].
	waitClasses := IdentitySet withAll: (named value: #(#Semaphore #DelayWaitTimeout #BlockClosure #FullBlockClosure #Process)).
	sleepClasses := IdentitySet withAll: (named value: #(#Delay #Duration)).
	lockClasses := IdentitySet withAll: (named value: #(#Mutex #Monitor)).
	queueClasses := IdentitySet withAll: (named value: #(#SharedQueue #WaitfreeQueue)).
	socketClasses := IdentitySet withAll: (named value: #(#Socket #SocketStream #SecureSocketStream #SqueakSSL #WebSocket)).
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> discoverReadyAt: now [
	"A process that becomes runnable shows up in a ready list, so new processes are found here without a heap walk."

	1 to: Processor activeProcess priority - 1 do: [:priority |
		(Processor waitingProcessesAt: priority) do: [:each | self laneFor: each at: now]].
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAProcessSampler >> drawingCauseOf: aProcess [
	"From the top frames: a BitBlt primitive in Morphic drawing, or a GL call through raylib. Answers 0 if neither."

	| ctx |
	ctx := aProcess ifNotNil: [aProcess suspendedContext].
	1 to: 3 do: [:k | | cls |
		ctx ifNil: [^ 0].
		cls := ctx method method methodClass theNonMetaClass.
		((cls includesBehavior: Form) or: [(cls includesBehavior: Canvas) or: [(cls includesBehavior: BitBlt) or: [cls includesBehavior: GrafPort]]]) ifTrue: [^ 6].
		((cls name beginsWith: 'Rl') or: [cls name beginsWith: 'SRRaylib']) ifTrue: [^ 7].
		ctx := ctx sender].
	^ 0
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessSampler >> externalCalls [
	^ externalCalls
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessSampler >> externalCalls: aWatchOrNil [
	externalCalls := aWatchOrNil.
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> firstSampleAtOrAfter: millis [
	"Answers total + 1 when there is none."

	| n |
	n := total.
	[n >= self oldestSampleNumber and: [(ticks at: (self slotOf: n)) >= millis]] whileTrue: [n := n - 1].
	^ n + 1
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> forgetContexts [
	"Waiting contexts reach their receivers, a world among them; a stopped sampler must not keep it."

	laneLastContext atAllPut: nil.
	laneLastPc atAllPut: nil.
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessSampler >> forgetGoneLanes [
	"Unpreemptive, since a tick between two of these stores would see half a lane."

	| n |
	n := 0.
	[1 to: maxLanes do: [:lane |
		((lanes at: lane) notNil and: [(laneState at: lane) = 9]) ifTrue: [
			laneIndex removeKey: (lanes at: lane) ifAbsent: nil.
			lanes at: lane put: nil.
			laneLabels at: lane put: nil.
			laneState at: lane put: 0.
			laneIntervalSite at: lane put: nil.
			n := n + 1]].
	 n > 0 ifTrue: [laneGeneration := laneGeneration + 1]] valueUnpreemptively.
	1 to: maxLanes do: [:lane | (lanes at: lane) ifNil: [self clearLane: lane]].
	^ n
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:46'
}
SWAProcessSampler >> frameCountAt: slot [
	"SRWorld frameCount at that tick; frames in a span are the difference."

	^ frameCounts at: slot
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> gcMillisAt: slot [
	^ gcMillis at: slot
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessSampler >> goneLaneCount [
	^ (1 to: maxLanes) count: [:lane | (lanes at: lane) notNil and: [(laneState at: lane) = 9]]
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> initialize [
	super initialize.
	periodMillis := 5.
	capacity := 36000.
	maxLanes := 48.
	minIntervalMillis := 20.
	stallThresholdMillis := 10.
	intervalCapacity := 8192.
	stallCapacity := 2048.
	running := false.
	self allocateBuffers.
	self collectWaitClasses.
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> intervalsSince: fromMillis [
	"Indices into the interval ring, newest first."

	| result n i |
	result := OrderedCollection new.
	n := intervalCount.
	[n > 0 and: [n > (intervalCount - intervalCapacity)]] whileTrue: [
		i := n - 1 \\ intervalCapacity + 1.
		(intervalEnd at: i) < fromMillis ifTrue: [^ result].
		result add: i.
		n := n - 1].
	^ result
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> isRunning [
	^ running == true and: [process notNil and: [process isTerminated not]]
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> labelFor: aProcess [
	| named ctx origin |
	aProcess == Project current uiProcess ifTrue: [^ 'Morphic UI'].
	named := aProcess instVarNamed: 'name'.
	named ifNotNil: [^ named asString].
	ctx := aProcess suspendedContext.
	[ctx notNil] whileTrue: [
		ctx method method == (ProcessorScheduler class >> #idleProcess) ifTrue: [^ 'idle'].
		ctx method method == (Delay class >> #runTimerEventLoop) ifTrue: [^ 'Delay timer'].
		(ctx method method == (BlockClosure >> #newProcess)) ifFalse: [origin := ctx].
		ctx := ctx sender].
	origin ifNil: [^ 'process ', aProcess identityHash printString].
	^ (self nameOfMethod: origin method method), ' ', (origin receiver identityHash \\ 10000) printString
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> lane: lane changesTo: state process: aProcess at: now [
	| old since |
	old := laneState at: lane.
	since := laneSince at: lane.
	(old > 0 and: [now - since >= (self minimumIntervalFor: old)])
		ifTrue: [self recordLane: lane state: old from: since to: now].
	laneState at: lane put: state.
	laneSince at: lane put: now.
	laneIntervalSite at: lane put: (self siteOf: aProcess state: state lane: lane).
	state = 9 ifTrue: [
		laneLastContext at: lane put: nil.
		laneLastPc at: lane put: nil].
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneFor: aProcess at: now [
	^ (laneIndex at: aProcess ifAbsent: nil) ifNil: [self addLane: aProcess at: now]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneGeneration [
	^ laneGeneration
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneLabelAt: lane [
	^ laneLabels at: lane
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneProcessAt: lane [
	^ lanes at: lane
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneSinceAt: lane [
	^ laneSince at: lane
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneSiteAt: lane [
	^ laneIntervalSite at: lane
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> laneStateAt: lane [
	^ laneState at: lane
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> lastError [
	^ lastError
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> latenessAt: slot [
	^ lateness at: slot
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> maxLanes [
	^ maxLanes
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> minIntervalMillis: anInteger [
	minIntervalMillis := anInteger.
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> minimumIntervalFor: state [
	"Sleeping is the normal way to idle and would flood the log; a long run is a process not yielding."

	state = 3 ifTrue: [^ SmallInteger maxVal].
	state = 9 ifTrue: [^ SmallInteger maxVal].
	state = 1 ifTrue: [^ minIntervalMillis * 5].
	^ minIntervalMillis
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> nameOfMethod: aCompiledMethod [
	aCompiledMethod ifNil: [^ '-'].
	^ aCompiledMethod methodClass name, '>>', aCompiledMethod selector
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAProcessSampler >> noteStallAt: slot preempted: aProcess since: previous [
	"The cause is whatever covers at least half the lateness: GC time from the VM, else the longest watched call that ended in the gap."

	| i late call cause who |
	late := lateness at: slot.
	call := 0.
	cause := 4.
	(gcMillis at: slot) * 2 >= late
		ifTrue: [cause := 1]
		ifFalse: [
			(externalCalls notNil and: [previous notNil]) ifTrue: [
				call := externalCalls longestCallEndingAfter: previous.
				(call > 0 and: [(externalCalls millisAt: call) * 2 >= late])
					ifTrue: [cause := (externalCalls wrapperAt: call) kind == #file ifTrue: [3] ifFalse: [2]]
					ifFalse: [call := 0]].
			(cause = 4 and: [self wasIdle: aProcess]) ifTrue: [cause := 5]].
	cause = 4 ifTrue: [(self drawingCauseOf: aProcess) > 0 ifTrue: [cause := self drawingCauseOf: aProcess]].
	slotCause at: slot put: cause.
	who := call > 0 ifTrue: [externalCalls processAt: call] ifFalse: [aProcess].
	stallCount := stallCount + 1.
	i := stallCount - 1 \\ stallCapacity + 1.
	stallTime at: i put: (ticks at: slot) - late.
	stallMillis at: i put: late.
	stallGc at: i put: (gcMillis at: slot).
	stallCause at: i put: cause.
	stallCall at: i put: (call > 0 ifTrue: [(externalCalls wrapperAt: call) methodName]).
	stallLabel at: i put: (who ifNil: ['-'] ifNotNil: [laneLabels at: (laneIndex at: who ifAbsent: [0]) ifAbsent: ['-']]).
	stallSite at: i put: (self stackOf: aProcess).
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> oldestSampleNumber [
	^ total - capacity + 1 max: 1
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> ownMicrosPerTick [
	^ total = 0 ifTrue: [0] ifFalse: [selfMicros / total]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> periodMillis [
	^ periodMillis
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> periodMillis: anInteger [
	periodMillis := anInteger max: 1.
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> printHeaderOn: aStream samples: samples from: from now: now [
	| span |
	span := samples > 1 ifTrue: [now - (from max: (ticks at: (total - samples \\ capacity + 1)))] ifFalse: [0].
	aStream nextPutAll: 'SWAProcessSampler '; nextPutAll: (self isRunning ifTrue: ['recording'] ifFalse: ['stopped']).
	lastError ifNotNil: [aStream nextPutAll: ' (error: '; nextPutAll: lastError; nextPut: $)].
	aStream nextPutAll: ', '; print: samples; nextPutAll: ' samples over ';
		nextPutAll: (self seconds: span); nextPutAll: ', period '; print: periodMillis; nextPutAll: ' ms'.
	samples > 1 ifTrue: [aStream nextPutAll: ' ('; nextPutAll: (self tenths: span / (samples - 1)); nextPutAll: ' ms actual)'].
	total > 0 ifTrue: [
		aStream nextPutAll: ', own cost '; print: selfMicros // total;
			nextPutAll: ' us/tick avg, '; print: maxSelfMicros; nextPutAll: ' us max'].
	aStream cr.
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> printIntervalsSince: from on: aStream now: now [
	| found |
	found := (self intervalsSince: from) asSortedCollection: [:a :b |
		((intervalEnd at: a) - (intervalStart at: a)) >= ((intervalEnd at: b) - (intervalStart at: b))].
	aStream nextPutAll: 'longest ended intervals ('; print: found size; nextPutAll: ' of at least '; print: minIntervalMillis;
		nextPutAll: ' ms, runs of at least '; print: minIntervalMillis * 5; nextPutAll: ' ms):'; cr.
	(found first: (found size min: 25)) do: [:i |
		aStream
			nextPutAll: ((self seconds: (intervalEnd at: i) - (intervalStart at: i)) padded: #left to: 9 with: $ );
			nextPutAll: '  ';
			nextPutAll: ((self class stateNameOf: (intervalState at: i)) padded: #right to: 7 with: $ );
			nextPutAll: (((intervalLabel at: i) ifNil: ['?']) truncateTo: 34);
			nextPutAll: '  ended '; nextPutAll: (self seconds: now - (intervalEnd at: i)); nextPutAll: ' ago';
			nextPutAll: '  in '; nextPutAll: (self nameOfMethod: (intervalSite at: i)); cr]
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> printLanes: counts on: aStream now: now [
	| order |
	aStream nextPutAll: ('process' padded: #right to: 34 with: $ ), 'pri'.
	self class stateNames do: [:each | aStream nextPutAll: ((each first: (each size min: 6)) padded: #left to: 7 with: $ )].
	aStream nextPutAll: '   now'; cr.
	order := (1 to: maxLanes) select: [:lane | (lanes at: lane) notNil and: [((counts at: lane) inject: 0 into: [:a :b | a + b]) > 0]].
	order := order asSortedCollection: [:a :b | (lanes at: a) priority >= (lanes at: b) priority].
	order do: [:lane | | c n |
		c := counts at: lane.
		n := c inject: 0 into: [:a :b | a + b].
		aStream nextPutAll: (((laneLabels at: lane) truncateTo: 33) padded: #right to: 34 with: $ ).
		aStream nextPutAll: ((lanes at: lane) priority printString padded: #left to: 3 with: $ ).
		c do: [:k | aStream nextPutAll: ((k = 0 ifTrue: ['.'] ifFalse: [self tenths: k * 100 / n]) padded: #left to: 7 with: $ )].
		aStream nextPutAll: '   '; nextPutAll: (self class stateNameOf: (laneState at: lane));
			nextPutAll: ' '; nextPutAll: (self seconds: now - (laneSince at: lane)); cr]
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> printOpenWaitsOn: aStream now: now [
	"The current state of every lane that has not slept or run for the last second, with its stack."

	aStream nextPutAll: 'still waiting (at least 1 s, not sleeping):'; cr.
	1 to: maxLanes do: [:lane | | state p ctx |
		state := laneState at: lane.
		p := lanes at: lane.
		(p notNil and: [(state between: 2 and: 8) and: [state ~= 3 and: [now - (laneSince at: lane) >= 1000]]]) ifTrue: [
			aStream nextPutAll: '  '; nextPutAll: (laneLabels at: lane); nextPutAll: ' ('; print: p priority;
				nextPutAll: ') '; nextPutAll: (self class stateNameOf: state); nextPutAll: ' for ';
				nextPutAll: (self seconds: now - (laneSince at: lane)); cr.
			ctx := p suspendedContext.
			1 to: 8 do: [:k | ctx ifNotNil: [
				aStream nextPutAll: '      '; print: ctx; cr.
				ctx := ctx sender]]]]
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAProcessSampler >> printStallsSince: from on: aStream now: now [
	| found byCause |
	found := OrderedCollection new.
	byCause := Array new: self class causeNames size withAll: 0.
	stallCount to: (stallCount - stallCapacity + 1 max: 1) by: -1 do: [:n | | i |
		i := n - 1 \\ stallCapacity + 1.
		(stallTime at: i) >= from ifTrue: [
			found add: i.
			(stallCause at: i) > 0 ifTrue: [byCause at: (stallCause at: i) put: (byCause at: (stallCause at: i)) + (stallMillis at: i)]]].
	aStream nextPutAll: 'VM stall ms by cause:'.
	self class causeNames doWithIndex: [:name :k | aStream space; nextPutAll: name; space; print: (byCause at: k)].
	externalCalls ifNil: [aStream nextPutAll: '  (FFI and file calls not watched)'].
	aStream cr.
	found := found asSortedCollection: [:a :b | (stallMillis at: a) >= (stallMillis at: b)].
	aStream nextPutAll: 'longest VM stalls ('; print: found size; nextPutAll: '), with the stack of the process on the CPU when the VM came back:'; cr.
	(found first: (found size min: 15)) do: [:i | | site |
		aStream
			nextPutAll: (((stallMillis at: i) printString, ' ms') padded: #left to: 9 with: $ );
			nextPutAll: '  '; nextPutAll: (((stallCause at: i) between: 1 and: self class causeNames size) ifTrue: [self class causeNames at: (stallCause at: i)] ifFalse: ['?']);
			nextPutAll: '  gc '; print: (stallGc at: i); nextPutAll: ' ms  ';
			nextPutAll: (self seconds: now - (stallTime at: i)); nextPutAll: ' ago  ';
			nextPutAll: ((stallLabel at: i) ifNil: ['-']).
		(stallCall at: i) ifNotNil: [:name | aStream nextPutAll: '  in '; nextPutAll: name].
		aStream cr.
		site := stallSite at: i.
		(site isKindOf: Array)
			ifTrue: [site do: [:m | aStream nextPutAll: '            '; nextPutAll: (self nameOfMethod: m); cr]]
			ifFalse: [aStream nextPutAll: '            '; nextPutAll: (self nameOfMethod: site); cr]].
	externalCalls ifNotNil: [aStream cr. externalCalls printOn: aStream top: 25. aStream cr. externalCalls printCallersOn: aStream]
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> queueDepthAt: slot kind: index [
	"index 1 events, 2 deferred UI messages, 3 XR frame actions."

	^ queueDepths at: slot - 1 * 3 + index
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> recordLane: lane state: state from: start to: end [
	| i |
	intervalCount := intervalCount + 1.
	i := intervalCount - 1 \\ intervalCapacity + 1.
	intervalLane at: i put: lane.
	intervalState at: i put: state.
	intervalStart at: i put: start.
	intervalEnd at: i put: end.
	intervalSite at: i put: (laneIntervalSite at: lane).
	intervalLabel at: i put: (laneLabels at: lane).
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> report [
	^ self reportLast: nil
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> reportLast: seconds [
	| now from counts samples maxQueues stalls stallMs stallGc |
	now := Time millisecondClockValue.
	from := seconds ifNil: [0] ifNotNil: [now - (seconds * 1000)].
	samples := 0.
	maxQueues := Array new: 3 withAll: 0.
	stalls := 0. stallMs := 0. stallGc := 0.
	self slotsSince: from do: [:slot |
		samples := samples + 1.
		1 to: 3 do: [:q | maxQueues at: q put: ((maxQueues at: q) max: (queueDepths at: slot - 1 * 3 + q))].
		(lateness at: slot) >= stallThresholdMillis ifTrue: [
			stalls := stalls + 1.
			stallMs := stallMs + (lateness at: slot).
			stallGc := stallGc + (gcMillis at: slot)]].
	counts := self stateCountsSince: from.
	^ String streamContents: [:s |
		self printHeaderOn: s samples: samples from: from now: now.
		s nextPutAll: 'VM stalls >= '; print: stallThresholdMillis; nextPutAll: ' ms: '; print: stalls;
			nextPutAll: ', '; print: stallMs; nextPutAll: ' ms, of which GC '; print: stallGc; nextPutAll: ' ms'; cr.
		s nextPutAll: 'queue maxima: events '; print: maxQueues first;
			nextPutAll: ', deferred UI messages '; print: (maxQueues at: 2);
			nextPutAll: ', XR frame actions '; print: maxQueues last; cr; cr.
		self printLanes: counts on: s now: now.
		s cr.
		self printIntervalsSince: from on: s now: now.
		s cr.
		self printOpenWaitsOn: s now: now.
		s cr.
		self printStallsSince: from on: s now: now]
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> rescan [
	"Process allInstances walks the heap: about 20 ms on the desktop image, a stall of its own."

	| now |
	now := Time millisecondClockValue.
	Process allInstances do: [:each |
		(each isTerminated or: [each == process or: [each == Processor activeProcess]])
			ifFalse: [self laneFor: each at: now]].
]

{
	#category : #lanes,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> reusableLaneAt: now [
	"The lane whose process ended longest ago; a lane is kept for a second after its end so it can still be seen."

	| best bestSince |
	best := 0.
	bestSince := now - 1000.
	1 to: maxLanes do: [:lane |
		((laneState at: lane) = 9 and: [(laneSince at: lane) <= bestSince]) ifTrue: [
			best := lane.
			bestSince := laneSince at: lane]].
	^ best
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> run [
	"An error ends the run instead of opening a debugger on a priority-79 process."

	[[running] whileTrue: [
		delay wait.
		running ifTrue: [self timedTick]]]
		on: Error
		do: [:e |
			lastError := e description.
			running := false].
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> sample: aProcess lane: lane preempted: preempted at: now [
	| state list |
	aProcess isTerminated
		ifTrue: [state := 9]
		ifFalse: [
			aProcess == preempted
				ifTrue: [state := 1]
				ifFalse: [
					list := aProcess suspendingList.
					list isNil
						ifTrue: [state := 8]
						ifFalse: [
							list == (Processor waitingProcessesAt: aProcess priority)
								ifTrue: [state := 2]
								ifFalse: [state := self blockedKindOf: aProcess lane: lane]]]].
	state = (laneState at: lane) ifFalse: [
		self lane: lane changesTo: state process: aProcess at: now].
	^ state
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> sampleQueuesAt: slot [
	| base |
	base := slot - 1 * 3.
	queueDepths at: base + 1 put: (eventQueue ifNil: [0] ifNotNil: [:queue | queue size]).
	queueDepths at: base + 2 put: (deferredUIMessages ifNil: [0] ifNotNil: [:queue | queue size]).
	queueDepths at: base + 3 put: (SRWorld current ifNil: [0] ifNotNil: [:world | world pendingFrameActions size]).
]

{
	#category : #printing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> seconds: millis [
	millis < 1000 ifTrue: [^ millis rounded printString, ' ms'].
	^ (self tenths: millis / 1000), ' s'
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> siteOf: aProcess state: state lane: lane [
	(state between: 3 and: 7) ifTrue: [^ laneSite at: lane].
	state = 9 ifTrue: [^ nil].
	^ aProcess suspendedContext ifNotNil: [:ctx | ctx method method]
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> slotOf: sampleNumber [
	^ sampleNumber - 1 \\ capacity + 1
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> slotsSince: fromMillis do: aBlock [
	"Newest first. aBlock gets the slot index."

	| n slot |
	n := total.
	[n > 0 and: [n > (total - capacity)]] whileTrue: [
		slot := n - 1 \\ capacity + 1.
		(ticks at: slot) < fromMillis ifTrue: [^ self].
		aBlock value: slot.
		n := n - 1].
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:22'
}
SWAProcessSampler >> stackOf: aProcess [
	"Allocates, but only once per stall."

	| ctx methods |
	ctx := aProcess ifNotNil: [aProcess suspendedContext].
	methods := OrderedCollection new.
	[ctx notNil and: [methods size < 6]] whileTrue: [
		methods add: ctx method method.
		ctx := ctx sender].
	^ methods asArray
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> stallThresholdMillis [
	^ stallThresholdMillis
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> stallThresholdMillis: anInteger [
	stallThresholdMillis := anInteger.
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> start [
	self isRunning ifTrue: [^ self].
	running := true.
	startMillis := Time millisecondClockValue.
	lastTick := nil.
	lastGcTotal := nil.
	lastError := nil.
	delay := Delay forMilliseconds: periodMillis.
	self cacheQueues.
	self rescan.
	process := [self run] newProcess.
	process
		name: 'SWA process sampler';
		priority: Processor timingPriority - 1.
	process resume.
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> stateAt: slot lane: lane [
	^ states at: slot - 1 * maxLanes + lane
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> stateCountsSince: fromMillis [
	"lane -> counts per state code 1..9."

	| counts |
	counts := (1 to: maxLanes) collect: [:i | Array new: 9 withAll: 0].
	self slotsSince: fromMillis do: [:slot | | base |
		base := slot - 1 * maxLanes.
		1 to: maxLanes do: [:lane | | s |
			s := states at: base + lane.
			s > 0 ifTrue: [(counts at: lane) at: s put: ((counts at: lane) at: s) + 1]]].
	^ counts
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> stop [
	running := false.
	process ifNotNil: [:p |
		p == Processor activeProcess ifFalse: [p terminate]].
	process := nil.
	self forgetContexts.
]

{
	#category : #printing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> tenths: aNumber [
	^ aNumber asFloat printShowingDecimalPlaces: 1
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:46'
}
SWAProcessSampler >> tick [
	| now slot preempted base gcTotal previous |
	now := Time millisecondClockValue.
	previous := lastTick.
	total := total + 1.
	slot := total - 1 \\ capacity + 1.
	ticks at: slot put: now.
	lateness at: slot put: (lastTick ifNil: [0] ifNotNil: [now - lastTick - periodMillis max: 0]).
	lastTick := now.
	gcTotal := (Smalltalk vmParameterAt: 8) + (Smalltalk vmParameterAt: 10).
	gcMillis at: slot put: gcTotal - (lastGcTotal ifNil: [gcTotal]).
	lastGcTotal := gcTotal.
	frameCounts at: slot put: SRWorld frameCount.
	slotCause at: slot put: 0.
	preempted := Processor preemptedProcess.
	self discoverReadyAt: now.
	onCpu at: slot put: (preempted ifNil: [0] ifNotNil: [self laneFor: preempted at: now]).
	base := slot - 1 * maxLanes.
	1 to: maxLanes do: [:lane |
		states at: base + lane put: ((lanes at: lane)
			ifNil: [0]
			ifNotNil: [:p | self sample: p lane: lane preempted: preempted at: now])].
	self sampleQueuesAt: slot.
	(lateness at: slot) >= stallThresholdMillis ifTrue: [
		self noteStallAt: slot preempted: preempted since: previous].
]

{
	#category : #samples,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:52'
}
SWAProcessSampler >> tickAt: slot [
	^ ticks at: slot
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:51'
}
SWAProcessSampler >> timedTick [
	| t0 cost |
	t0 := Time utcMicrosecondClock.
	self tick.
	cost := Time utcMicrosecondClock - t0.
	selfMicros := selfMicros + cost.
	cost > maxSelfMicros ifTrue: [maxSelfMicros := cost].
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:50'
}
SWAProcessSampler >> total [
	^ total
]

{
	#category : #sampling,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAProcessSampler >> wasIdle: aProcess [
	"Nothing ran in the gap when the process on the CPU is only now resuming from a Delay: the VM slept and the OS woke it late."

	| ctx |
	ctx := aProcess ifNotNil: [aProcess suspendedContext].
	ctx ifNil: [^ false].
	^ ctx method method methodClass == Delay and: [ctx method method selector == #wait]
]
