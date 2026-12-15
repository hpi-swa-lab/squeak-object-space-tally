"
Times one FFI or file primitive and reports it to its SWAExternalCallWatch. Overrides run:with:in: without the capturing layer: these methods are leaves, and their callers include the terminal pump and the render loop, so the path is two clock reads and the forward.

Milliseconds, from Time millisecondClockValue: Time highResClock reads different counters in interpreted and jitted code on the ARM64 VM, and the microsecond clock moves in 1 to 2 ms steps. Totals over many calls stay right, since a call is rounded up or down depending on where it starts.
"
Class {
	#name : #SWAExternalCallWrapper,
	#superclass : #SWAMethodWrapper,
	#instVars : [
		'watch',
		'kind',
		'totalTicks',
		'maxTicks',
		'callers'
	],
	#category : #'SWA-GCStats',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #callers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWrapper >> callers [
	^ callers
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:43'
}
SWAExternalCallWrapper >> isFree [
	^ ((theClass compiledMethodAt: selector ifAbsent: [nil]) isKindOf: SWAMethodWrapper) not
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:43'
}
SWAExternalCallWrapper >> isInstalled [
	^ (theClass compiledMethodAt: selector ifAbsent: [nil]) == self
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWrapper >> kind [
	^ kind
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWrapper >> maxTicks [
	^ maxTicks
]

{
	#category : #callers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWrapper >> noteCaller [
	| ctx method |
	ctx := thisContext sender sender.
	[ctx notNil and: [(watch isFileMachinery: ctx method method methodClass)]] whileTrue: [ctx := ctx sender].
	ctx ifNil: [^ self].
	method := ctx method method.
	callers at: method put: (callers at: method ifAbsent: [0]) + 1.
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWrapper >> onClass: aClass selector: aSelector watch: aWatch kind: aSymbol [
	self onClass: aClass selector: aSelector.
	evictAt := nil.
	watch := aWatch.
	kind := aSymbol.
	totalTicks := 0.
	maxTicks := 0.
]

{
	#category : #callers,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWrapper >> recordCallers [
	"thisContext costs about a microsecond; only for the rarer file primitives."

	callers := Dictionary new.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWrapper >> reset [
	count := 0.
	totalTicks := 0.
	maxTicks := 0.
	callers ifNotNil: [callers := Dictionary new].
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWrapper >> run: aSelector with: anArray in: aReceiver [
	"No ensure: a block per call costs more than most of these calls; a call that unwinds goes unrecorded."

	| t0 result millis |
	callers ifNotNil: [self noteCaller].
	t0 := Time millisecondClockValue.
	result := aReceiver withArgs: anArray executeMethod: originalMethod.
	millis := Time millisecondClockValue - t0.
	count := count + 1.
	totalTicks := totalTicks + millis.
	millis > maxTicks ifTrue: [maxTicks := millis].
	millis > 0 ifTrue: [watch note: self from: t0 ticks: millis].
	^ result
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWrapper >> totalTicks [
	^ totalTicks
]
