Class {
	#name : #SWAPaneHeaderTest,
	#superclass : #TestCase,
	#instVars : [
		'pane'
	],
	#category : #'SWA-Base'
}

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:32'
}
SWAPaneHeaderTest >> setUp [
	| root map overlay |
	root := SWACodeRootNode new name: 'SWAGame'; addPackages: 'SWAGame'; yourself.
	map := SWACodeTreemapMorph on: root.
	map extent: 1000 @ 600.
	overlay := SWACodeTreemapOverlay new treemapMorph: map; extent: map extent; yourself.
	map overlayMorph: overlay; addMorph: overlay.
	pane := (SWAPane on: map) extent: 1200 @ 800; yourself.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:32'
}
SWAPaneHeaderTest >> testCodeViewsAreOneToggle [
	| toggle |
	toggle := self toggleSelecting: #classDiagram.
	self assert: #codeMap equals: toggle selectedKey.
	self deny: ((pane instVarNamed: 'headerRow') submorphs anySatisfy: [:each |
		(each isKindOf: SimpleButtonMorph) and: [each label = 'Class diagram']]).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:32'
}
SWAPaneHeaderTest >> testDepthIsOneToggle [
	| toggle |
	toggle := self toggleSelecting: #method.
	pane setDepth: #class.
	self assert: #class equals: toggle selectedKey.
	self assert: 'P' equals: (toggle textOf: toggle segments first).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:32'
}
SWAPaneHeaderTest >> testFullDepthShowsAsTheDeepest [
	pane view leafKind: nil.
	self assert: pane depthOrder last equals: (self toggleSelecting: #method) selectedKey
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:32'
}
SWAPaneHeaderTest >> toggleSelecting: aKey [
	^ (pane instVarNamed: 'headerRow') submorphs detect: [:each |
		(each isKindOf: SWASegmentedToggle) and: [each segments anySatisfy: [:segment | segment key == aKey]]]
]
