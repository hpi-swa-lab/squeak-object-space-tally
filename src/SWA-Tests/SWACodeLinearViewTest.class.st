Class {
	#name : #SWACodeLinearViewTest,
	#superclass : #TestCase,
	#instVars : [
		'view'
	],
	#category : #'SWA-Tests'
}

{
	#category : #support,
	#'squeak_changestamp' : 'jl-MCPServer 11/19/2026 11:11'
}
SWACodeLinearViewTest >> codeRowNames [
	^ self codeRowNodes collect: [:each | each name]
]

{
	#category : #private,
	#'squeak_changestamp' : 'jl-MCPServer 11/19/2026 11:11'
}
SWACodeLinearViewTest >> codeRowNodes [
	^ ((view instVarNamed: 'content') allMorphs
		select: [:each | each isKindOf: SWALinearCodeMorph])
		collect: [:each | each node]
]

{
	#category : #private,
	#'squeak_changestamp' : 'jl-MCPServer 11/19/2026 11:11'
}
SWACodeLinearViewTest >> headerNames [
	^ ((view instVarNamed: 'rows') keys reject: [:each | each isKindOf: SWACodeMethodNode]) collect: [:each | each name]
]

{
	#category : #running,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 17:31'
}
SWACodeLinearViewTest >> setUp [
	view := SWACodeLinearView new.
	view setRoot: (SWACodeRootNode new addPackages: 'SWA-Widgets'; yourself).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 17:31'
}
SWACodeLinearViewTest >> testANodeTheTreeNoLongerHoldsGetsNoRowAndNoLoop [
	| stale |
	stale := view keyIndex at: 'SWASplitter>>resizeAction:'.
	stale parent forgetChildren.
	view codeChanged.
	view selectedNode: stale.
	self assert: (view instVarNamed: 'selectedRow') isNil.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 17:31'
}
SWACodeLinearViewTest >> testDepthMShowsNoSource [
	view leafKind: #method.
	self assert: self codeRowNames isEmpty.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 17:31'
}
SWACodeLinearViewTest >> testDepthSShowsEverySource [
	self assert: (self codeRowNames includes: 'resizeAction:').
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/19/2026 11:11'
}
SWACodeLinearViewTest >> testFocusCollapsesTheOtherClassesInsteadOfHidingThem [
	view zoomInto: (view keyIndex at: 'SWASplitter').
	self assert: (self headerNames includes: 'SWASearchFieldMorph').
	self assert: (self codeRowNames includes: 'resizeAction:').
	self deny: (self codeRowNodes anySatisfy: [:each | each parent parent name = 'SWASearchFieldMorph']).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 17:31'
}
SWACodeLinearViewTest >> testSelectingInsideACollapsedNodeExpandsToIt [
	view leafKind: #class.
	self deny: (self codeRowNames includes: 'resizeAction:').
	view leafKind: #source.
	view toggle: (view keyIndex at: 'SWASplitter') event: nil from: nil.
	self deny: (self codeRowNames includes: 'resizeAction:').
	view selectNodeForKey: 'SWASplitter>>resizeAction:'.
	self assert: (self codeRowNames includes: 'resizeAction:').
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/19/2026 11:15'
}
SWACodeLinearViewTest >> testTogglingKeepsTheToggledRowInPlace [
	| splitter content before |
	view extent: 600 @ 300; fullBounds; step.
	view selectNodeForKey: 'SWAComboFieldMorph'.
	splitter := view keyIndex at: 'SWASplitter'.
	content := view instVarNamed: 'content'.
	(view instVarNamed: 'scrollPane') vScrollBar setValue: ((view instVarNamed: 'rows') at: splitter) top - content top - 100.
	before := self viewportTopOf: splitter.
	self assert: 100 equals: before.
	view toggle: splitter event: nil from: nil.
	self assert: before equals: (self viewportTopOf: splitter).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 17:31'
}
SWACodeLinearViewTest >> testZoomIsAClassOrPackage [
	view zoomInto: (view keyIndex at: 'SWASplitter>>resizeAction:').
	self assert: #class -> 'SWASplitter' equals: view currentFocus.
	view zoomOut.
	self assert: view currentFocus ~= (#class -> 'SWASplitter').
]

{
	#category : #private,
	#'squeak_changestamp' : 'jl-MCPServer 11/19/2026 11:15'
}
SWACodeLinearViewTest >> viewportTopOf: aNode [
	^ ((view instVarNamed: 'rows') at: aNode) top - (view instVarNamed: 'content') top - (view instVarNamed: 'scrollPane') scroller offset y
]
