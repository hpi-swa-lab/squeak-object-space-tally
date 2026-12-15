"
Live view of an SWAProcessSampler: one lane per process, time running right to left. A cell shows the shares of the states sampled in its column, stacked.

Above the process lanes, the VM lane shows the sampler's lateness (red from the stall threshold up, GC share in coral) and the queue lane the deepest of the Sensor event queue, the deferred UI messages and the XR frame actions.

Owns its sampler: recording starts when the morph enters a world and stops when it leaves.
"
Class {
	#name : #SWAProcessLanesMorph,
	#superclass : #Morph,
	#instVars : [
		'sampler',
		'form',
		'msPerColumn',
		'paintedUntil',
		'nextSample',
		'laneOrder',
		'generation',
		'counts',
		'frozen',
		'font',
		'watch',
		'watchSelection',
		'tinyFont',
		'clockOffset',
		'endedShown'
	],
	#classVars : [
		'HiddenLanePatterns',
		'HideEndedLanes',
		'StateColors'
	],
	#category : #'SWA-GCStats',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #colors,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAProcessLanesMorph class >> causeColors [
	"GC, FFI, file, unknown, idle, BitBlt, GL."

	^ {GcGraph coralColor. Color r: 0.62 g: 0.12 b: 0.55. Color r: 0.20 g: 0.40 b: 0.85. self stallColor. Color r: 0.70 g: 0.72 b: 0.75. Color r: 0.85 g: 0.65 b: 0.10. Color r: 0.30 g: 0.62 b: 0.25}
]

{
	#category : #colors,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> colorForState: aCode [
	^ self stateColors at: aCode + 1
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph class >> hiddenLanePatterns [
	<preference: 'Process Lanes: hidden lanes'
		category: 'SqueakXR'
		description: 'Comma-separated patterns (* is a wildcard) for process labels that Process Lanes does not show. The sampler still records them.'
		type: #String>
	^ HiddenLanePatterns ifNil: [HiddenLanePatterns := 'OpenCode sessions']
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph class >> hiddenLanePatterns: aString [
	HiddenLanePatterns := aString.
	self refreshAll.
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:08'
}
SWAProcessLanesMorph class >> hideEndedLanes [
	<preference: 'Process Lanes: hide ended processes'
		category: 'SqueakXR'
		description: 'Remove a lane from Process Lanes 2 s after its process has ended. Off: ended processes sink to the bottom.'
		type: #Boolean>
	^ HideEndedLanes ifNil: [HideEndedLanes := false]
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph class >> hideEndedLanes: aBoolean [
	HideEndedLanes := aBoolean.
	self refreshAll.
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph class >> hidesLabel: aString [
	aString ifNil: [^ false].
	^ self patternList anySatisfy: [:pattern | pattern notEmpty and: [pattern match: aString]]
]

{
	#category : #'class initialization',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:12'
}
SWAProcessLanesMorph class >> initialize [
	(TheWorldMenu respondsTo: #registerOpenCommand:) ifFalse: [^ self].
	TheWorldMenu unregisterOpenCommandWithReceiver: self.
	TheWorldMenu registerOpenCommand: {
		'SWA Process: Process Lanes'.
		{self. #open}.
		'Live lanes of every Squeak process: running, starved, sleeping or blocked, plus VM stalls by cause, input queues and XR frame time'}
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> open [
	| window |
	Smalltalk at: #World ifAbsent: [^ nil].
	World ifNil: [^ nil].
	window := (SystemWindow labelled: 'SWA Process Lanes') model: nil.
	window addMorph: self new frame: (0 @ 0 corner: 1 @ 1).
	window setWindowColor: GcGraph windowColor.
	window openInWorld.
	window extent: 820 @ 460.
	window center: World center.
	^ window
]

{
	#category : #colors,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> paintOrder [
	"Top to bottom in a cell: what a reader looks for first sits on top."

	^ #(2 4 1 5 6 7 8 3 9)
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph class >> patternList [
	^ (self hiddenLanePatterns findTokens: ',') collect: [:each | each withBlanksTrimmed]
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph class >> refreshAll [
	"Through the UI process, which is the one stepping the windows."

	self allInstances do: [:each |
		each world ifNotNil: [Project current addDeferredUIMessage: [each repaintAll. each changed]]].
]

{
	#category : #colors,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> stallColor [
	^ Color r: 0.80 g: 0.15 b: 0.15
]

{
	#category : #colors,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> stateColors [
	"Index = state code + 1."

	^ StateColors ifNil: [StateColors := {
		GcGraph backgroundColor.
		Color r: 0.16 g: 0.36 b: 0.47.
		Color r: 0.93 g: 0.42 b: 0.18.
		Color r: 0.88 g: 0.92 b: 0.95.
		Color r: 0.55 g: 0.30 b: 0.65.
		Color r: 0.35 g: 0.72 b: 0.66.
		Color r: 0.62 g: 0.80 b: 0.86.
		Color r: 0.72 g: 0.74 b: 0.77.
		Color r: 0.96 g: 0.88 b: 0.62.
		Color r: 0.97 g: 0.97 b: 0.97}]
]

{
	#category : #colors,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessLanesMorph class >> stripeColor [
	^ Color r: 0.94 g: 0.96 b: 0.97
]

{
	#category : #'class initialization',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> unload [
	(TheWorldMenu respondsTo: #unregisterOpenCommandWithReceiver:)
		ifTrue: [TheWorldMenu unregisterOpenCommandWithReceiver: self]
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph class >> xrMenuOpen: aMenu [
	<xrMenu: #(world apps) label: 'Process Lanes' priority: 320>
	"Open in the 2D world; the framework promotes the window into 3D."
	^ self open
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:08'
}
SWAProcessLanesMorph >> clockOffset [
	"Milliseconds from Time millisecondClockValue to local wall-clock time, so ticks fall on whole 10 s of the clock."

	^ clockOffset ifNil: [clockOffset := Time localMicrosecondClock // 1000 - Time millisecondClockValue]
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> columnCount [
	^ form width - self labelWidth max: 1
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:08'
}
SWAProcessLanesMorph >> computeLaneOrder [
	"Running processes by priority, then ended ones, the latest ended first."

	| order ended |
	order := (1 to: sampler maxLanes) select: [:lane | self isShownLane: lane].
	ended := [:lane | (sampler laneStateAt: lane) = 9].
	^ (order asSortedCollection: [:a :b | | ea eb pa pb |
		ea := ended value: a.
		eb := ended value: b.
		ea = eb
			ifTrue: [
				ea
					ifTrue: [(sampler laneSinceAt: a) >= (sampler laneSinceAt: b)]
					ifFalse: [
						pa := (sampler laneProcessAt: a) priority.
						pb := (sampler laneProcessAt: b) priority.
						pa > pb or: [pa = pb and: [a <= b]]]]
			ifFalse: [eb]]) asArray
]

{
	#category : #drawing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> drawOn: aCanvas [
	aCanvas drawImage: form at: self topLeft.
]

{
	#category : #menu,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessLanesMorph >> dropGoneLanes [
	sampler forgetGoneLanes.
	self repaintAll.
	self changed.
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> editHiddenLanes [
	(UIManager default
		request: 'Hide processes whose label matches (comma-separated, * is a wildcard)'
		initialAnswer: self class hiddenLanePatterns)
			ifNotNil: [:answer | self class hiddenLanePatterns: answer].
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:08'
}
SWAProcessLanesMorph >> endedCount [
	^ laneOrder count: [:lane | (sampler laneStateAt: lane) = 9]
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> extent: aPoint [
	super extent: (aPoint max: 420 @ 160).
	sampler ifNil: [^ self].
	form := Form extent: self extent depth: 32.
	self repaintAll.
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:55'
}
SWAProcessLanesMorph >> font [
	^ font ifNil: [font := TextStyle default fontOfPointSize: 8]
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:47'
}
SWAProcessLanesMorph >> frameLaneHeight [
	^ self font height * 2
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:47'
}
SWAProcessLanesMorph >> frameLaneTop [
	^ self queueLaneTop + self queueLaneHeight + 2
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:22'
}
SWAProcessLanesMorph >> frameSummary [
	"Over the last second."

	| last first frames span |
	sampler total < 2 ifTrue: [^ 'frame time'].
	last := sampler total.
	first := sampler firstSampleAtOrAfter: (sampler tickAt: (sampler slotOf: last)) - 1000.
	first := first max: sampler oldestSampleNumber.
	frames := (sampler frameCountAt: (sampler slotOf: last)) - (sampler frameCountAt: (sampler slotOf: first)).
	frames <= 0 ifTrue: [^ 'frame time: no XR frames'].
	span := (sampler tickAt: (sampler slotOf: last)) - (sampler tickAt: (sampler slotOf: first)).
	^ 'frame time ', (span / frames printShowingDecimalPlaces: 1), ' ms, ', (frames * 1000 / span) rounded printString, ' fps (50 ms = full)'
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessLanesMorph >> goneButtonBounds [
	"In form coordinates; the header is repainted with the labels."

	| w |
	w := (self font widthOfString: 'drop gone 00') + 12.
	^ (form width - w - 4) @ 1 extent: w @ (self font height + 2)
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> graphLeft [
	^ self labelWidth
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> handlesMouseDown: anEvent [
	^ true
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> hasExpiredLane [
	"An ended lane still on screen that the preference wants gone."

	self class hideEndedLanes ifFalse: [^ false].
	^ laneOrder anySatisfy: [:lane | (self isShownLane: lane) not]
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:07'
}
SWAProcessLanesMorph >> headerHeight [
	"Legend, then the tick labels, then 4 px of tick marks that scroll with the graph; no text reaches those."

	^ self tickLabelTop + self tinyFont height + 6
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> headerText [
	| hidden |
	frozen ifTrue: [^ 'frozen, menu to resume'].
	sampler isRunning ifFalse: [^ 'stopped', (sampler lastError ifNil: [''] ifNotNil: [:e | ': ', e])].
	hidden := laneOrder ifNil: [0] ifNotNil: [self hiddenCount].
	^ msPerColumn printString, ' ms/px, ', (self columnCount * msPerColumn // 1000) printString, ' s',
		(hidden > 0 ifTrue: [', ', hidden printString, ' hidden'] ifFalse: [''])
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> hiddenCount [
	^ ((1 to: sampler maxLanes) count: [:lane | (sampler laneProcessAt: lane) notNil]) - laneOrder size
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> hideLane: lane [
	| label |
	label := sampler laneLabelAt: lane.
	label ifNil: [^ self].
	self class hiddenLanePatterns: (self class hiddenLanePatterns isEmpty
		ifTrue: [label]
		ifFalse: [self class hiddenLanePatterns, ', ', label]).
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> initialize [
	super initialize.
	msPerColumn := 100.
	frozen := false.
	counts := Array new: 10 withAll: 0.
	sampler := SWAProcessSampler new.
	self extent: 800 @ 420.
]

{
	#category : #watching,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> installWatch [
	watchSelection ifNil: [^ self].
	watch := SWAExternalCallWatch new.
	watch watchDefault.
	watchSelection == #graphics ifTrue: [watch watchGraphics].
	watch install.
	sampler externalCalls: watch.
]

{
	#category : #world,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> intoWorld: aWorld [
	"Promoting the window into XR moves it between worlds; recording and watching resume on arrival."

	super intoWorld: aWorld.
	sampler start.
	watch ifNil: [self installWatch].
]

{
	#category : #menu,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> invokeMenu: anEvent [
	| menu lane |
	menu := MenuMorph new defaultTarget: self.
	menu addTitle: 'Process Lanes'.
	menu add: (frozen ifTrue: ['resume'] ifFalse: ['freeze']) action: #toggleFrozen.
	menu add: 'report: last 60 s' selector: #openReport: argument: 60.
	menu add: 'report: whole recording' selector: #openReport: argument: nil.
	menu add: 'rescan processes' action: #rescan.
	menu addLine.
	lane := self laneAtPoint: anEvent position.
	lane ifNotNil: [
		menu add: 'hide "', (sampler laneLabelAt: lane), '"' selector: #hideLane: argument: lane].
	menu add: 'edit hidden lanes...' action: #editHiddenLanes.
	menu add: ((self class hideEndedLanes ifTrue: ['[x] '] ifFalse: ['[ ] ']), 'hide ended processes') action: #toggleHideEnded.
	menu add: 'drop lanes of ended processes' action: #dropGoneLanes.
	menu addLine.
	menu add: ((watchSelection == #default ifTrue: ['[x] '] ifFalse: ['[ ] ']), 'watch FFI + file calls (terminal, SQLite, files)') selector: #watchCalls: argument: #default.
	menu add: ((watchSelection == #graphics ifTrue: ['[x] '] ifFalse: ['[ ] ']), '... and GL / OpenXR / OpenAL (costs frame time)') selector: #watchCalls: argument: #graphics.
	watch ifNotNil: [menu add: 'stop watching calls' action: #stopWatching].
	menu addLine.
	#(20 50 100 250 1000) do: [:ms |
		menu
			add: ((ms = msPerColumn ifTrue: ['[x] '] ifFalse: ['[ ] ']), ms printString, ' ms per pixel')
			selector: #msPerColumn:
			argument: ms].
	menu popUpEvent: anEvent in: self world.
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:55'
}
SWAProcessLanesMorph >> isAlarming: state process: aProcess since: millis [
	"Runnable without the CPU, or waiting for a lock, for a second. The idle process is always runnable."

	millis < 1000 ifTrue: [^ false].
	aProcess priority = Processor lowestPriority ifTrue: [^ false].
	^ state = 2 or: [state = 4]
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> isShownLane: lane [
	| p |
	p := sampler laneProcessAt: lane.
	p ifNil: [^ false].
	(self class hidesLabel: (sampler laneLabelAt: lane)) ifTrue: [^ false].
	^ (self class hideEndedLanes and: [(sampler laneStateAt: lane) = 9
		and: [Time millisecondClockValue - (sampler laneSinceAt: lane) >= 2000]]) not
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:30'
}
SWAProcessLanesMorph >> labelOffset [
	^ self rowHeight - self font height // 2
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:56'
}
SWAProcessLanesMorph >> labelWidth [
	^ (self font widthOfString: '40 SWATermMorph>>startPump 1234  suspended 10.0 s') + 8
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> laneAtPoint: aPoint [
	| index |
	index := (aPoint y - self top - (self laneTop: 1)) // self rowHeight + 1.
	(index between: 1 and: (laneOrder size min: self visibleLaneCount)) ifFalse: [^ nil].
	^ laneOrder at: index
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:47'
}
SWAProcessLanesMorph >> laneTop: index [
	^ self frameLaneTop + self frameLaneHeight + 4 + (index - 1 * self rowHeight)
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessLanesMorph >> mouseDown: anEvent [
	anEvent yellowButtonPressed ifTrue: [^ self invokeMenu: anEvent].
	((self goneButtonBounds translateBy: self topLeft) containsPoint: anEvent position)
		ifTrue: [^ self dropGoneLanes].
	(self laneAtPoint: anEvent position) ifNotNil: [:lane | self openStackOf: lane].
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> msPerColumn [
	^ msPerColumn
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> msPerColumn: anInteger [
	msPerColumn := anInteger.
	self repaintAll.
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:08'
}
SWAProcessLanesMorph >> needsReorder [
	"A lane ended since the order was made, so it has to sink, or to go."

	^ self endedCount ~= endedShown or: [self hasExpiredLane]
]

{
	#category : #menu,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> openReport: secondsOrNil [
	(Workspace new contents: (sampler reportLast: secondsOrNil))
		openLabel: 'Process Lanes report'.
]

{
	#category : #menu,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> openStackOf: lane [
	| p text |
	p := sampler laneProcessAt: lane.
	p ifNil: [^ self].
	text := String streamContents: [:s | | ctx |
		s nextPutAll: (sampler laneLabelAt: lane); nextPutAll: '  priority '; print: p priority; cr.
		s nextPutAll: (SWAProcessSampler stateNameOf: (sampler laneStateAt: lane)); nextPutAll: ' for ';
			nextPutAll: (sampler seconds: Time millisecondClockValue - (sampler laneSinceAt: lane));
			nextPutAll: ', in '; nextPutAll: (sampler nameOfMethod: (sampler laneSiteAt: lane)); cr; cr.
		ctx := p suspendedContext.
		1 to: 30 do: [:k | ctx ifNotNil: [s print: ctx; cr. ctx := ctx sender]]].
	(Workspace new contents: text) openLabel: (sampler laneLabelAt: lane).
]

{
	#category : #world,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> outOfWorld: aWorld [
	"Wrappers must not outlive the window, or a snapshot keeps them."

	super outOfWorld: aWorld.
	sampler stop.
	self uninstallWatch.
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:47'
}
SWAProcessLanesMorph >> paintColumn: col from: start [
	| end x first last offset |
	end := start + msPerColumn.
	x := self graphLeft + col - 1.
	offset := self clockOffset.
	form fill: (x @ (self headerHeight - 4) extent: 1 @ (form height - self headerHeight + 4)) fillColor: GcGraph backgroundColor.
	self paintStripesFrom: x width: 1.
	end - 1 + offset // 10000 > (start - 1 + offset // 10000) ifTrue: [
		form fill: (x @ (self headerHeight - 4) extent: 1 @ 4) fillColor: GcGraph slateColor].
	nextSample := nextSample max: sampler oldestSampleNumber.
	[nextSample <= sampler total and: [(sampler tickAt: (sampler slotOf: nextSample)) < start]]
		whileTrue: [nextSample := nextSample + 1].
	first := nextSample.
	[nextSample <= sampler total and: [(sampler tickAt: (sampler slotOf: nextSample)) < end]]
		whileTrue: [nextSample := nextSample + 1].
	last := nextSample - 1.
	last < first ifTrue: [^ self].
	self paintVmAt: x from: first to: last.
	self paintQueuesAt: x from: first to: last.
	self paintFrameTimeAt: x from: first to: last.
	1 to: (laneOrder size min: self visibleLaneCount) do: [:index |
		self paintLane: (laneOrder at: index) top: (self laneTop: index) at: x from: first to: last]
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:47'
}
SWAProcessLanesMorph >> paintFrameTimeAt: x from: first to: last [
	"Mean frame time over the column: its time span over the frames SRWorld completed in it. Full lane height is 50 ms; no bar without frames."

	| before frames span h barHeight ms |
	before := first - 1 max: sampler oldestSampleNumber.
	before = last ifTrue: [^ self].
	frames := (sampler frameCountAt: (sampler slotOf: last)) - (sampler frameCountAt: (sampler slotOf: before)).
	frames <= 0 ifTrue: [^ self].
	span := (sampler tickAt: (sampler slotOf: last)) - (sampler tickAt: (sampler slotOf: before)).
	ms := span / frames.
	h := self frameLaneHeight.
	barHeight := ((ms min: 50) * h / 50) rounded max: 1.
	form
		fill: (x @ (self frameLaneTop + h - barHeight) extent: 1 @ barHeight)
		fillColor: GcGraph deepOceanColor.
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:14'
}
SWAProcessLanesMorph >> paintHeaderOn: aCanvas font: aFont [
	"The legend stops short of the button; entries that do not fit are left out."

	| x box button label |
	aCanvas drawString: self headerText at: 4 @ 2 font: aFont color: GcGraph slateColor.
	button := self goneButtonBounds.
	x := self labelWidth.
	box := self swatchSize.
	SWAProcessSampler stateNames doWithIndex: [:name :code | | w |
		w := box + 12 + (aFont widthOfString: name).
		(code < 9 and: [x + w < (button left - 4)]) ifTrue: [
			aCanvas fillRectangle: (x @ 4 extent: box @ box) color: (self class colorForState: code).
			aCanvas drawString: name at: (x + box + 4) @ 2 font: aFont color: GcGraph slateColor].
		x := x + w].
	label := 'drop gone ', sampler goneLaneCount printString.
	aCanvas fillRectangle: button color: GcGraph paleOceanColor.
	aCanvas frameRectangle: button color: GcGraph slateColor.
	aCanvas drawString: label at: (button left + 6) @ (button top + 1) font: aFont color: GcGraph slateColor.
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:31'
}
SWAProcessLanesMorph >> paintLabelOf: lane top: top on: aCanvas font: aFont now: now [
	| p state since status color label room box y |
	p := sampler laneProcessAt: lane.
	state := sampler laneStateAt: lane.
	since := now - (sampler laneSinceAt: lane) max: 0.
	box := self swatchSize.
	y := top + self labelOffset.
	aCanvas fillRectangle: (2 @ (y + 2) extent: box @ box) color: (self class colorForState: state).
	status := (SWAProcessSampler stateNameOf: state), ' ', (sampler seconds: since).
	color := (self isAlarming: state process: p since: since)
		ifTrue: [self class stallColor]
		ifFalse: [GcGraph slateColor].
	aCanvas
		drawString: status
		at: (self labelWidth - 4 - (aFont widthOfString: status)) @ y font: aFont color: color.
	room := self labelWidth - 16 - box - (aFont widthOfString: status).
	label := p priority printString, ' ', (sampler laneLabelAt: lane).
	[label size > 1 and: [(aFont widthOfString: label) > room]] whileTrue: [label := label allButLast].
	aCanvas drawString: label at: (box + 6) @ y font: aFont color: GcGraph slateColor.
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:47'
}
SWAProcessLanesMorph >> paintLabels [
	| canvas now |
	canvas := form getCanvas.
	now := Time millisecondClockValue.
	canvas fillRectangle: (0 @ 0 extent: self labelWidth @ form height) color: GcGraph backgroundColor.
	canvas fillRectangle: (self labelWidth @ 0 extent: form width @ (self headerHeight - 4)) color: GcGraph backgroundColor.
	self paintStripesFrom: 0 width: self labelWidth.
	self paintHeaderOn: canvas font: self font.
	self paintTickLabelsOn: canvas.
	self paintVmLabelOn: canvas.
	canvas drawString: (self queueSummaryAt: now) at: 4 @ self queueLaneTop font: self font color: GcGraph slateColor.
	canvas drawString: self frameSummary at: 4 @ self frameLaneTop font: self font color: GcGraph slateColor.
	1 to: (laneOrder size min: self visibleLaneCount) do: [:index |
		self paintLabelOf: (laneOrder at: index) top: (self laneTop: index) on: canvas font: self font now: now].
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:30'
}
SWAProcessLanesMorph >> paintLane: lane top: top at: x from: first to: last [
	| n h acc |
	counts atAllPut: 0.
	first to: last do: [:i | | s |
		s := sampler stateAt: (sampler slotOf: i) lane: lane.
		counts at: s + 1 put: (counts at: s + 1) + 1].
	n := last - first + 1.
	h := self rowHeight - 3.
	acc := 0.
	self class paintOrder do: [:state | | c y0 |
		c := counts at: state + 1.
		c > 0 ifTrue: [
			y0 := top + (acc * h // n).
			acc := acc + c.
			form fill: (x @ y0 extent: 1 @ (top + (acc * h // n) - y0)) fillColor: (self class colorForState: state)]].
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> paintNewColumns [
	| n columns |
	generation = sampler laneGeneration ifFalse: [^ self repaintAll].
	n := Time millisecondClockValue - paintedUntil // msPerColumn.
	n <= 0 ifTrue: [^ self].
	columns := self columnCount.
	n >= columns ifTrue: [^ self repaintAll].
	self shiftGraphBy: n.
	1 to: n do: [:i |
		self paintColumn: columns - n + i from: paintedUntil + (i - 1 * msPerColumn)].
	paintedUntil := paintedUntil + (n * msPerColumn).
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> paintQueuesAt: x from: first to: last [
	"Full lane height is 20 queued items; the colour says which queue is deepest."

	| depth kind h barHeight |
	depth := 0. kind := 1.
	first to: last do: [:n | | slot |
		slot := sampler slotOf: n.
		1 to: 3 do: [:k | | d |
			d := sampler queueDepthAt: slot kind: k.
			d > depth ifTrue: [depth := d. kind := k]]].
	depth = 0 ifTrue: [^ self].
	h := self queueLaneHeight.
	barHeight := (depth min: 20) * h // 20 max: 1.
	form
		fill: (x @ (self queueLaneTop + h - barHeight) extent: 1 @ barHeight)
		fillColor: (self class colorForState: (#(2 4 5) at: kind)).
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:32'
}
SWAProcessLanesMorph >> paintStripesFrom: x width: w [
	| rows |
	rows := laneOrder size min: self visibleLaneCount.
	2 to: rows by: 2 do: [:index |
		form fill: (x @ (self laneTop: index) extent: w @ (self rowHeight - 1)) fillColor: self class stripeColor].
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:08'
}
SWAProcessLanesMorph >> paintTickLabelsOn: aCanvas [
	"Right to left, skipping a label that would overlap its right neighbour."

	| offset tick x label w lastLeft columns |
	paintedUntil ifNil: [^ self].
	offset := self clockOffset.
	columns := self columnCount.
	lastLeft := form width.
	tick := paintedUntil + offset // 10000 * 10000 - offset.
	[x := self graphLeft + columns - ((paintedUntil - tick) // msPerColumn).
	 x >= self graphLeft] whileTrue: [
		label := (Time fromSeconds: tick + offset // 1000 \\ 86400) print24.
		w := self tinyFont widthOfString: label.
		(x + (w // 2) < (lastLeft - 6) and: [x - (w // 2) >= self graphLeft]) ifTrue: [
			aCanvas drawString: label at: (x - (w // 2)) @ self tickLabelTop font: self tinyFont color: GcGraph slateColor.
			lastLeft := x - (w // 2)].
		tick := tick - 10000].
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> paintVmAt: x from: first to: last [
	"Full lane height is 100 ms; the colour is the cause of the latest tick in the column."

	| late gc cause h bottom barHeight gcHeight |
	late := 0. gc := 0. cause := 0.
	first to: last do: [:n | | slot |
		slot := sampler slotOf: n.
		(sampler latenessAt: slot) > late ifTrue: [
			late := sampler latenessAt: slot.
			cause := sampler causeAt: slot].
		gc := gc max: (sampler gcMillisAt: slot)].
	h := self vmLaneHeight.
	bottom := self vmLaneTop + h.
	form fill: (x @ (bottom - 1) extent: 1 @ 1) fillColor: GcGraph shallowOceanColor.
	late = 0 ifTrue: [^ self].
	barHeight := (late min: 100) * h // 100 max: 1.
	form fill: (x @ (bottom - barHeight) extent: 1 @ barHeight) fillColor: (cause = 0
		ifTrue: [GcGraph shallowOceanColor]
		ifFalse: [self class causeColors at: cause]).
	gc = 0 ifTrue: [^ self].
	gcHeight := ((gc min: late) min: 100) * h // 100 max: 1.
	form fill: (x @ (bottom - gcHeight) extent: 1 @ gcHeight) fillColor: GcGraph coralColor.
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:42'
}
SWAProcessLanesMorph >> paintVmLabelOn: aCanvas [
	"Wraps within the label column: anything wider is drawn into the graph, and the graph scrolls it into a smear."

	| x y box line |
	box := self swatchSize.
	line := self font height.
	y := self vmLaneTop + 2.
	aCanvas drawString: 'VM stall' at: 4 @ y font: self font color: GcGraph slateColor.
	watch ifNil: [aCanvas drawString: '(no FFI watch)' at: (12 + (self font widthOfString: 'VM stall')) @ y font: self font color: GcGraph slateColor].
	x := 4.
	y := y + line.
	SWAProcessSampler causeNames doWithIndex: [:name :k | | w |
		w := box + 9 + (self font widthOfString: name).
		x + w > self labelWidth ifTrue: [x := 4. y := y + line].
		aCanvas fillRectangle: (x @ (y + 2) extent: box @ box) color: (self class causeColors at: k).
		aCanvas drawString: name at: (x + box + 3) @ y font: self font color: GcGraph slateColor.
		x := x + w].
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:04'
}
SWAProcessLanesMorph >> queueLaneHeight [
	^ self font height * 2
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> queueLaneTop [
	^ self vmLaneTop + self vmLaneHeight + 2
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> queueSummaryAt: now [
	| slot |
	sampler total = 0 ifTrue: [^ 'queues'].
	slot := sampler slotOf: sampler total.
	^ 'queues: events ', (sampler queueDepthAt: slot kind: 1) printString,
		'  UI msgs ', (sampler queueDepthAt: slot kind: 2) printString,
		'  XR frame ', (sampler queueDepthAt: slot kind: 3) printString
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:08'
}
SWAProcessLanesMorph >> repaintAll [
	| columns |
	form ifNil: [^ self].
	form fillColor: GcGraph backgroundColor.
	generation := sampler laneGeneration.
	laneOrder := self computeLaneOrder.
	endedShown := self endedCount.
	columns := self columnCount.
	paintedUntil := Time millisecondClockValue // msPerColumn * msPerColumn.
	nextSample := sampler firstSampleAtOrAfter: paintedUntil - (columns * msPerColumn).
	1 to: columns do: [:col |
		self paintColumn: col from: paintedUntil - (columns - col + 1 * msPerColumn)].
	self paintLabels.
]

{
	#category : #menu,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> rescan [
	sampler rescan.
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:30'
}
SWAProcessLanesMorph >> rowHeight [
	^ self font height * 3 // 2
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> sampler [
	^ sampler
]

{
	#category : #painting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> shiftGraphBy: columns [
	| top |
	top := self headerHeight - 4.
	form
		copy: (self graphLeft @ top extent: (self columnCount - columns) @ (form height - top))
		from: (self graphLeft + columns) @ top
		in: form
		rule: Form over.
]

{
	#category : #stepping,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:08'
}
SWAProcessLanesMorph >> step [
	frozen ifTrue: [^ self].
	self needsReorder
		ifTrue: [self repaintAll]
		ifFalse: [self paintNewColumns].
	self paintLabels.
	self changed.
]

{
	#category : #stepping,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> stepTime [
	"Each step changes the window, which in XR re-uploads its texture."

	^ 200
]

{
	#category : #watching,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> stopWatching [
	watchSelection := nil.
	self uninstallWatch.
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:30'
}
SWAProcessLanesMorph >> swatchSize [
	^ self font height - 4
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:07'
}
SWAProcessLanesMorph >> tickLabelTop [
	^ self font height + 4
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:07'
}
SWAProcessLanesMorph >> tinyFont [
	"The default style stops at 15 px; this bitmap font has a crisp 10 px size."

	^ tinyFont ifNil: [tinyFont := (TextStyle named: 'Bitmap DejaVu Sans')
		ifNil: [self font]
		ifNotNil: [:style | style fontOfPointSize: 7.5]]
]

{
	#category : #menu,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> toggleFrozen [
	frozen := frozen not.
	frozen ifFalse: [self repaintAll].
	self paintLabels.
	self changed.
]

{
	#category : #filtering,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:07'
}
SWAProcessLanesMorph >> toggleHideEnded [
	self class hideEndedLanes: self class hideEndedLanes not.
]

{
	#category : #watching,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> uninstallWatch [
	watch ifNotNil: [watch uninstall].
	watch := nil.
	sampler externalCalls: nil.
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:53'
}
SWAProcessLanesMorph >> visibleLaneCount [
	^ form height - (self laneTop: 1) // self rowHeight max: 0
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:03'
}
SWAProcessLanesMorph >> vmLaneHeight [
	^ self font height * 9 // 2
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:05'
}
SWAProcessLanesMorph >> vmLaneTop [
	^ self headerHeight + 2
]

{
	#category : #stepping,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 12:54'
}
SWAProcessLanesMorph >> wantsSteps [
	^ true
]

{
	#category : #watching,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:39'
}
SWAProcessLanesMorph >> watchCalls: aSymbol [
	"#default: terminal, SQLite and file primitives; #graphics adds GL, OpenXR and OpenAL."

	self stopWatching.
	watchSelection := aSymbol.
	self installWatch.
]
