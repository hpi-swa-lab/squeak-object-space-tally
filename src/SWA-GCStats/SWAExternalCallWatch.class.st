"
Wraps chosen FFI and file primitives and keeps, per method, count, total and longest time, plus a ring of the calls of 1 ms or more. While one of these calls runs no Smalltalk process runs, so SWAProcessSampler matches the ring against its late ticks to say whether a stall was FFI or file I/O.

Install from the UI process; never leave wrappers in an image that is snapshotted (uninstall, or SWAMethodWrapper uninstallAllStrayWrappers).
"
Class {
	#name : #SWAExternalCallWatch,
	#superclass : #Object,
	#instVars : [
		'wrappers',
		'ticksPerMs',
		'longTicks',
		'capacity',
		'count',
		'callWrapper',
		'callProcess',
		'callStart',
		'callEnd',
		'installed',
		'installedAt'
	],
	#category : #'SWA-GCStats',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #'class initialization',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:44'
}
SWAExternalCallWatch class >> initialize [
	Smalltalk addToShutDownList: self.
]

{
	#category : #'system startup',
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:44'
}
SWAExternalCallWatch class >> shutDown: quitting [
	"A snapshot must not keep wrappers on file and FFI primitives."

	self allInstances do: [:each | each isInstalled ifTrue: [each uninstall]].
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:41'
}
SWAExternalCallWatch >> initialize [
	super initialize.
	wrappers := OrderedCollection new.
	installed := false.
	capacity := 4096.
	count := 0.
	ticksPerMs := 1.
	longTicks := 1.
	callWrapper := Array new: capacity.
	callProcess := Array new: capacity.
	callStart := Array new: capacity withAll: 0.
	callEnd := Array new: capacity withAll: 0.
]

{
	#category : #installing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAExternalCallWatch >> install [
	"A method another watch already wraps stays with that watch."

	installed ifTrue: [^ self].
	wrappers do: [:each | each isFree ifTrue: [each installNoFlush]].
	SWAMethodWrapper flushSystemCache.
	installed := true.
	installedAt := Time millisecondClockValue.
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAExternalCallWatch >> isFileMachinery: aClass [
	| cls |
	aClass ifNil: [^ false].
	cls := aClass theNonMetaClass.
	^ (cls includesBehavior: FileStream) or: [(cls includesBehavior: FileDirectory) or: [cls == SWAExternalCallWrapper or: [cls includesBehavior: PositionableStream]]]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:41'
}
SWAExternalCallWatch >> isInstalled [
	^ installed
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:41'
}
SWAExternalCallWatch >> longestCallEndingAfter: millis [
	"Answers the ring index, or 0."

	| best longest |
	best := 0.
	longest := 0.
	count to: (count - capacity + 1 max: 1) by: -1 do: [:n | | i |
		i := n - 1 \\ capacity + 1.
		(callEnd at: i) >= millis
			ifTrue: [
				(callEnd at: i) - (callStart at: i) > longest ifTrue: [
					best := i.
					longest := (callEnd at: i) - (callStart at: i)]]
			ifFalse: [^ best]].
	^ best
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> millis: ticks [
	^ ticks / ticksPerMs
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> millisAt: index [
	^ (callEnd at: index) - (callStart at: index) / ticksPerMs
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> note: aWrapper from: startTicks ticks: ticks [
	"Runs in the caller's process, at any priority; nothing here may call a wrapped method."

	| i |
	ticks < longTicks ifTrue: [^ self].
	count := count + 1.
	i := count - 1 \\ capacity + 1.
	callWrapper at: i put: aWrapper.
	callProcess at: i put: Processor activeProcess.
	callStart at: i put: startTicks.
	callEnd at: i put: startTicks + ticks.
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWatch >> printCallersOn: aStream [
	wrappers do: [:w |
		(w callers notNil and: [w callers notEmpty]) ifTrue: [
			aStream nextPutAll: w methodName; nextPutAll: ' called from:'; cr.
			((w callers associations asSortedCollection: [:a :b | a value >= b value]) asArray first: (w callers size min: 8)) do: [:each |
				aStream nextPutAll: (each value printString padded: #left to: 9 with: $ ); nextPutAll: '  ';
					nextPutAll: each key methodClass name; nextPutAll: '>>'; nextPutAll: each key selector; cr]]].
]

{
	#category : #reporting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:27'
}
SWAExternalCallWatch >> printOn: aStream top: n [
	| used |
	used := wrappers select: [:each | each count > 0].
	aStream nextPutAll: 'external calls since the watch was installed'.
	installedAt ifNotNil: [aStream nextPutAll: ' ('; print: Time millisecondClockValue - installedAt // 1000; nextPutAll: ' s ago)'].
	aStream nextPutAll: ', '; print: wrappers size; nextPutAll: ' methods watched, '; print: used size; nextPutAll: ' called, by total time:'; cr.
	aStream nextPutAll: '   total ms     calls    mean us    max ms  kind  method'; cr.
	((used asSortedCollection: [:a :b | a totalTicks >= b totalTicks]) asArray first: (used size min: n)) do: [:w |
		aStream
			nextPutAll: (((self millis: w totalTicks) printShowingDecimalPlaces: 1) padded: #left to: 11 with: $ );
			nextPutAll: (w count printString padded: #left to: 10 with: $ );
			nextPutAll: (((self millis: w totalTicks) * 1000 / w count printShowingDecimalPlaces: 1) padded: #left to: 11 with: $ );
			nextPutAll: (((self millis: w maxTicks) printShowingDecimalPlaces: 1) padded: #left to: 10 with: $ );
			nextPutAll: '  '; nextPutAll: (w kind asString padded: #right to: 5 with: $ );
			nextPutAll: ' '; nextPutAll: w methodName; cr]
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> processAt: index [
	^ callProcess at: index
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> reset [
	wrappers do: [:each | each reset].
	count := 0.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> ticksPerMs [
	^ ticksPerMs
]

{
	#category : #installing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:41'
}
SWAExternalCallWatch >> uninstall [
	"The wrappers stay, with their counts, for the report."

	wrappers do: [:each | each uninstallNoFlush].
	SWAMethodWrapper flushSystemCache.
	installed := false.
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:43'
}
SWAExternalCallWatch >> watch: aClass selector: aSelector kind: aSymbol [
	(aClass includesSelector: aSelector) ifFalse: [^ self].
	wrappers add: (SWAExternalCallWrapper new onClass: aClass selector: aSelector watch: self kind: aSymbol).
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> watchDefault [
	self watchTerminal; watchSqlite; watchFiles.
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> watchFfiOf: aClass [
	aClass selectors do: [:each |
		(aClass >> each) primitive = 120 ifTrue: [self watch: aClass selector: each kind: #ffi]].
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 16:24'
}
SWAExternalCallWatch >> watchFiles [
	#(#primOpen:writable: #primClose: #primCloseNoError: #primRead:into:startingAt:count: #primWrite:from:startingAt:count: #primFlush: #primSync: #primSize: #primSizeNoError: #primTruncate:to: #primSetPosition:to: #primGetPosition: #primAtEnd:)
		do: [:each | self watch: StandardFileStream selector: each kind: #file].
	#(#primCreateDirectory: #primDeleteDirectory: #primDeleteFileNamed: #primLookupEntryIn:index: #primLookupEntryIn:name: #primRename:to:)
		do: [:each | self watch: FileDirectory selector: each kind: #file].
	wrappers do: [:each | (each kind == #file and: [#(#primOpen:writable: #primLookupEntryIn:name: #primLookupEntryIn:index:) includes: each realMethod selector]) ifTrue: [each recordCallers]].
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> watchGraphics [
	"Thousands of calls per frame; the overhead shows in the frame time."

	#(#RlFunctions #OXRApi #AlFunctions) do: [:each |
		(Smalltalk classNamed: each) ifNotNil: [:cls | self watchFfiOf: cls]].
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> watchSqlite [
	(Smalltalk classNamed: #SqliteLibrary) ifNotNil: [:cls | self watchFfiOf: cls].
]

{
	#category : #selecting,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:43'
}
SWAExternalCallWatch >> watchTerminal [
	"Not getCellAt: one call per cell, about 200000 per second with two terminals open, never long; the wrapper would cost more than it can find."

	#(#SWATermKernel32 #SWATermLibrary #SWATermLibc) do: [:each |
		(Smalltalk classNamed: each) ifNotNil: [:cls | self watchFfiOf: cls]].
	wrappers removeAllSuchThat: [:each | each realMethod selector == #vterm_screen:getCellAt:into:].
]

{
	#category : #recording,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> wrapperAt: index [
	^ callWrapper at: index
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 15:38'
}
SWAExternalCallWatch >> wrappers [
	^ wrappers
]
