"
The view of an interactive heap diff: Record and Stop live in its Data flap like the trace recorder of SWATraceMorph, and each Stop replaces the root, so the window stays open across recordings.
"
Class {
	#name : #SWAHeapDiffTreemapMorph,
	#superclass : #SWASpaceTallyTreemapMorph,
	#instVars : [
		'heapDiff',
		'recording',
		'busy',
		'tenuredOnly',
		'status',
		'recordButton',
		'tenuredButton'
	],
	#category : #'SWA-HeapDiff',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph class >> open [
	| root view overlay pane window |
	root := SWASpaceTallyNode new.
	root setClassName: 'no recording yet' selfSize: 0 totalSize: 0.
	view := self on: root.
	overlay := SWASpaceTallyTreemapOverlay new.
	overlay treemapMorph: view.
	overlay extent: view extent.
	view overlayMorph: overlay.
	view addMorph: overlay.
	pane := SWAPane on: view.
	window := pane openInWindow.
	window setLabel: 'Heap Diff'.
	window extent: (Display extent * 0.6) rounded.
	window center: Display center.
	pane openData.
	^ window
]

{
	#category : #'xr menu',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph class >> xrMenuOpen: aMenu [
	<xrMenu: #(world profile memory) label: 'record / stop' priority: 210>
	"Open in the 2D world; the framework promotes the window into 3D."
	^ self open
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> atFrameBoundary: aBlock [
	"Both snapshots come from the same point: after the frame scavenger, before the next frame is built."
	SRWorld current
		ifNil: [aBlock value]
		ifNotNil: [:world | world addDeferredFrameMessage: aBlock].
]

{
	#category : #'data panel',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> dataPanelFor: aPane [
	| row statusMorph |
	row := Morph new
		color: Color transparent;
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		wrapDirection: #topToBottom;
		cellPositioning: #leftCenter;
		cellInset: 8;
		hResizing: #spaceFill;
		vResizing: #shrinkWrap;
		yourself.
	recordButton := (aPane buttonLabelled: 'Record' action: #toggleRecording) target: self; yourself.
	tenuredButton := (aPane buttonLabelled: 'Tenured only' action: #toggleTenuredOnly) target: self; yourself.
	tenuredButton setBalloonText: 'Show only what moved to old space, or every survivor of the last scavenge'.
	statusMorph := UpdatingStringMorph new
		target: self;
		getSelector: #recordingStatus;
		color: Color white;
		stepTime: 500;
		yourself.
	statusMorph contents: self recordingStatus.
	self updateButtons.
	row
		addMorphBack: recordButton;
		addMorphBack: tenuredButton;
		addMorphBack: statusMorph.
	^ row
]

{
	#category : #'data panel',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> hasDataPanel [
	^ true
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> initialize [
	super initialize.
	tenuredOnly := true.
	busy := false.
	status := 'Record, do the thing, Stop. Both snapshots follow a scavenge at a frame boundary.'.
]

{
	#category : #'data panel',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> recordingStatus [
	^ recording
		ifNil: [status]
		ifNotNil: ['Recording since frame ', recording startFrame printString, ', now ', SRWorld frameCount printString, '. Stop takes the second snapshot.']
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> showDiff [
	status := heapDiff summary, (tenuredOnly ifTrue: [', showing tenured'] ifFalse: [', showing all survivors']).
	self installRoot: heapDiff enrichedTallyWithProgress rootNode.
	(self ownerThatIsA: SystemWindow) ifNotNil: [:window |
		window setLabel: 'Heap Diff  ', heapDiff summary].
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> startRecording [
	| diff |
	busy := true.
	status := 'Waiting for the frame boundary...'.
	diff := SWARecordedHeapDiff new tenuredOnly: tenuredOnly; yourself.
	self atFrameBoundary: [
		[diff captureBaseline.
		recording := diff]
			ensure: [
				busy := false.
				self updateButtons]].
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> stopRecording [
	| diff |
	diff := recording.
	busy := true.
	self atFrameBoundary: [
		[diff captureAfter; diff.
		heapDiff := diff.
		recording := nil.
		self showDiff]
			ensure: [
				recording := nil.
				busy := false.
				self updateButtons]].
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> toggleRecording [
	busy ifTrue: [^ self].
	recording
		ifNil: [self startRecording]
		ifNotNil: [self stopRecording].
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> toggleTenuredOnly [
	tenuredOnly := tenuredOnly not.
	recording ifNotNil: [recording tenuredOnly: tenuredOnly].
	self updateButtons.
	heapDiff ifNotNil: [
		heapDiff tenuredOnly: tenuredOnly.
		self showDiff].
]

{
	#category : #'data panel',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:52'
}
SWAHeapDiffTreemapMorph >> updateButtons [
	recordButton ifNotNil: [
		recording
			ifNil: [recordButton label: 'Record'; color: (Color gray: 0.3).
				recordButton setBalloonText: 'Scavenge and snapshot the heap at the next frame boundary']
			ifNotNil: [recordButton label: 'Stop'; color: (Color r: 0.8 g: 0.1 b: 0.1).
				recordButton setBalloonText: 'Scavenge, snapshot again and show what survived']].
	tenuredButton ifNotNil: [
		tenuredButton label: (tenuredOnly ifTrue: ['Tenured only'] ifFalse: ['All survivors'])].
]
