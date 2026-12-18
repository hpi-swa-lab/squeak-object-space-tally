"
A heap diff between two frame boundaries picked by hand (Record, Stop). Both snapshots follow a scavenge, so the diff holds what survived it, split into tenured (old space) and still young.

The baseline keeps its young objects apart from the big snapshot array: an old array referring to young objects stays in the remembered set and adds ~47 ms to every scavenge while recording (2026-12-18).
"
Class {
	#name : #SWARecordedHeapDiff,
	#superclass : #SWAHeapDiff,
	#instVars : [
		'youngBefore',
		'newOld',
		'newYoung',
		'startFrame',
		'stopFrame',
		'startMicros',
		'stopMicros',
		'tenuredOnly',
		'beforeOldSize',
		'merged',
		'fullGCs'
	],
	#category : #'SWA-HeapDiff',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> baselineTable [
	"Open addressing on identityHash, compared with ==. An IdentityDictionary would allocate an Association for each of the millions of baseline objects."
	| table size factor |
	size := beforeOldSize * 4 // 3 + 1.
	factor := size // 4194304 + 1.
	table := Array new: size.
	1 to: beforeOldSize do: [:k | | obj i |
		obj := before at: k.
		obj ifNotNil: [
			i := obj identityHash * factor \\ size + 1.
			[(table at: i) == nil] whileFalse: [i := i \\ size + 1].
			table at: i put: obj]].
	^ table
]

{
	#category : #capturing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> captureAfter [
	Smalltalk garbageCollectMost.
	super captureAfter.
	fullGCs := (Smalltalk vmParameterAt: 7) - fullGCs.
	stopFrame := SRWorld frameCount.
	stopMicros := Time utcMicrosecondClock.
]

{
	#category : #capturing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> captureBaseline [
	"The scavenge after the split pays the one scan of the snapshot that drops it from the remembered set, before the recorded frames start."
	| boundary |
	Smalltalk garbageCollectMost.
	super captureBaseline.
	boundary := SWAYoungSpaceState new youngBoundaryIn: before.
	beforeOldSize := boundary - 1.
	youngBefore := before copyFrom: boundary to: before size.
	before from: boundary to: before size put: nil.
	Smalltalk garbageCollectMost.
	fullGCs := Smalltalk vmParameterAt: 7.
	startFrame := SRWorld frameCount.
	startMicros := Time utcMicrosecondClock.
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWARecordedHeapDiff >> countNewObjects [
	| objects counts |
	objects := self newObjects.
	counts := IdentityDictionary new.
	objects do: [:each | | cls |
		cls := self classOf: each.
		counts at: cls put: (counts at: cls ifAbsent: [0]) + 1].
	countsByClass := counts.
	newCount := objects size.
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> diff [
	"Old objects cannot die while the baseline holds them, and a scavenge does not move them: without a full GC in between, the old part of the after snapshot is the baseline in order with the tenured objects in between, and a merge with == finds those. A full GC can reorder old space (2026-12-18), then the hash table runs."
	(before isNil or: [after isNil])
		ifTrue: [^ self error: 'need captureBaseline then captureAfter first'].
	merged := self diffByMerge.
	merged ifFalse: [self diffByTable].
	before := after := youngBefore := nil.
	self countNewObjects.
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:40'
}
SWARecordedHeapDiff >> diffByMerge [
	"Answers false when the baseline is not found in order in the after snapshot."
	| youngStart youngSet old young i |
	youngStart := SWAYoungSpaceState new youngBoundaryIn: after.
	youngSet := self youngBeforeSet.
	old := OrderedCollection new.
	young := OrderedCollection new.
	i := 1.
	1 to: youngStart - 1 do: [:k | | obj |
		obj := after at: k.
		(i <= beforeOldSize and: [obj == (before at: i)])
			ifTrue: [i := i + 1]
			ifFalse: [
				((self isScaffolding: obj) or: [youngSet includesKey: obj])
					ifFalse: [old add: obj]]].
	i > beforeOldSize ifFalse: [^ false].
	youngStart to: after size do: [:k | | obj |
		obj := after at: k.
		((self isScaffolding: obj) or: [youngSet includesKey: obj])
			ifFalse: [young add: obj]].
	newOld := old asArray.
	newYoung := young asArray.
	^ true
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> diffByTable [
	| table youngSet youngStart old young |
	table := self baselineTable.
	youngSet := self youngBeforeSet.
	youngStart := SWAYoungSpaceState new youngBoundaryIn: after.
	old := OrderedCollection new.
	young := OrderedCollection new.
	1 to: after size do: [:k | | obj |
		obj := after at: k.
		(obj == nil or: [obj == table or: [(self isScaffolding: obj)
			or: [(youngSet includesKey: obj) or: [self table: table includes: obj]]]])
				ifFalse: [(k < youngStart ifTrue: [old] ifFalse: [young]) add: obj]].
	newOld := old asArray.
	newYoung := young asArray.
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:38'
}
SWARecordedHeapDiff >> initialize [
	super initialize.
	tenuredOnly := true.
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:40'
}
SWARecordedHeapDiff >> isScaffolding: anObject [
	^ anObject == before or: [anObject == after or: [anObject == youngBefore or: [anObject == self]]]
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWARecordedHeapDiff >> newObjects [
	^ tenuredOnly
		ifTrue: [newOld]
		ifFalse: [newOld , newYoung]
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:39'
}
SWARecordedHeapDiff >> openTreemapTitled [
	| win |
	win := self openEnrichedTreemapWithProgress.
	(win isKindOf: SystemWindow) ifTrue: [
		win setLabel: 'Heap diff, ', (tenuredOnly ifTrue: ['tenured'] ifFalse: ['all survivors']), ', ', self summary].
	^ win
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:38'
}
SWARecordedHeapDiff >> startFrame [
	^ startFrame
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:38'
}
SWARecordedHeapDiff >> stopFrame [
	^ stopFrame
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> summary [
	^ String streamContents: [:s |
		s nextPutAll: 'frames '; print: startFrame; nextPutAll: ' to '; print: stopFrame.
		s nextPutAll: ' ('; print: stopFrame - startFrame; nextPutAll: ' frames, '.
		s nextPutAll: ((stopMicros - startMicros) / 1000000.0 printShowingDecimalPlaces: 1); nextPutAll: ' s): '.
		s print: newOld size; nextPutAll: ' tenured, '; print: newYoung size; nextPutAll: ' still young'.
		fullGCs > 0 ifTrue: [s nextPutAll: ', '; print: fullGCs; nextPutAll: ' full GC(s) in between']]
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:43'
}
SWARecordedHeapDiff >> table: aTable includes: anObject [
	| size i probe |
	size := aTable size.
	i := anObject identityHash * (size // 4194304 + 1) \\ size + 1.
	[(probe := aTable at: i) == nil] whileFalse: [
		probe == anObject ifTrue: [^ true].
		i := i \\ size + 1].
	^ false
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:38'
}
SWARecordedHeapDiff >> tenuredOnly [
	^ tenuredOnly
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:38'
}
SWARecordedHeapDiff >> tenuredOnly: aBoolean [
	tenuredOnly := aBoolean.
	newOld ifNotNil: [self countNewObjects].
]

{
	#category : #diffing,
	#'squeak_changestamp' : 'jl-MCPServer 12/18/2026 10:40'
}
SWARecordedHeapDiff >> youngBeforeSet [
	| set |
	set := IdentityDictionary new: youngBefore size * 4 // 3 + 16.
	youngBefore do: [:each | set at: each put: nil].
	^ set
]
