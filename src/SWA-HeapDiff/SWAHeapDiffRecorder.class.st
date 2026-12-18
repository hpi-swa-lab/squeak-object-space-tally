"
Record / Stop panel for SWARecordedHeapDiff: an interactive frame-to-frame heap diff, like Profile / Memory / 1 frame, but the frames are whatever ran between the two clicks.
"
Class {
	#name : #SWAHeapDiffRecorder,
	#superclass : #Morph,
	#instVars : [
		'recording',
		'busy',
		'tenuredOnly',
		'recordButton',
		'tenuredButton',
		'statusMorph'
	],
	#category : #'SWA-HeapDiff',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder class >> open [
	| panel win |
	panel := self new.
	win := (SystemWindow labelled: 'Heap Diff Recorder') model: nil.
	win addMorph: panel frame: (0 @ 0 corner: 1 @ 1).
	win openInWorld.
	win extent: 560 @ 110.
	^ panel
]

{
	#category : #'xr menu',
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder class >> xrMenuOpen: aMenu [
	<xrMenu: #(world profile memory) label: 'record / stop' priority: 210>
	"Open in the 2D world; the framework promotes the window into 3D."
	^ self open
]

{
	#category : #private,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> atFrameBoundary: aBlock [
	"Both snapshots come from the same point: after the frame scavenger, before the next frame is built."
	SRWorld current
		ifNil: [aBlock value]
		ifNotNil: [:world | world addDeferredFrameMessage: aBlock].
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> initialize [
	super initialize.
	tenuredOnly := true.
	busy := false.
	self
		color: (Color gray: 0.15);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #leftCenter;
		cellInset: 8;
		layoutInset: 10;
		hResizing: #spaceFill;
		vResizing: #shrinkWrap.
	recordButton := SimpleButtonMorph new target: self; actionSelector: #toggleRecording; yourself.
	tenuredButton := SimpleButtonMorph new target: self; actionSelector: #toggleTenuredOnly; yourself.
	statusMorph := StringMorph new color: Color white; yourself.
	self addMorphBack: (self rowWith: {recordButton. tenuredButton}).
	self addMorphBack: statusMorph.
	self status: 'Record: scavenge and snapshot at the next frame boundary.'.
	self updateButtons.
]

{
	#category : #private,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> rowWith: morphs [
	| row |
	row := Morph new
		color: Color transparent;
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		cellInset: 8;
		hResizing: #shrinkWrap;
		vResizing: #shrinkWrap;
		yourself.
	morphs do: [:each | row addMorphBack: each].
	^ row
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> startRecording [
	| heapDiff |
	busy := true.
	self status: 'Waiting for the frame boundary...'.
	heapDiff := SWARecordedHeapDiff new tenuredOnly: tenuredOnly; yourself.
	self atFrameBoundary: [
		[heapDiff captureBaseline.
		recording := heapDiff.
		self status: 'Recording since frame ', heapDiff startFrame printString, '. Stop takes the second snapshot.']
			ensure: [
				busy := false.
				self updateButtons]].
]

{
	#category : #updating,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> status: aString [
	statusMorph contents: aString.
	statusMorph changed.
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> stopRecording [
	| heapDiff |
	heapDiff := recording.
	busy := true.
	self status: 'Waiting for the frame boundary...'.
	self atFrameBoundary: [
		[heapDiff captureAfter; diff.
		self status: heapDiff summary.
		heapDiff openTreemapTitled]
			ensure: [
				recording := nil.
				busy := false.
				self updateButtons]].
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> toggleRecording [
	busy ifTrue: [^ self].
	recording
		ifNil: [self startRecording]
		ifNotNil: [self stopRecording].
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> toggleTenuredOnly [
	tenuredOnly := tenuredOnly not.
	recording ifNotNil: [recording tenuredOnly: tenuredOnly].
	self updateButtons.
]

{
	#category : #updating,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWAHeapDiffRecorder >> updateButtons [
	recording
		ifNil: [recordButton label: 'Record'; color: (Color gray: 0.6)]
		ifNotNil: [recordButton label: 'Stop'; color: (Color r: 0.9 g: 0.3 b: 0.3)].
	tenuredButton label: (tenuredOnly ifTrue: ['Tenured only'] ifFalse: ['All survivors']).
]
