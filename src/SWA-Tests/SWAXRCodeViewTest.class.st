Class {
	#name : #SWAXRCodeViewTest,
	#superclass : #TestCase,
	#instVars : [
		'view'
	],
	#category : #'SWA-Tests'
}

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:27'
}
SWAXRCodeViewTest >> setUp [
	super setUp.
	view := SWAXRCodeView on: (SWACodeRootNode new name: 'SWA-Widgets'; addPackages: 'SWA-Widgets'; yourself).
	view extent: 800 @ 600.
	view ensureLayout.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:42'
}
SWAXRCodeViewTest >> testASelectedMethodShowsAtItsClassTile [
	| tile method |
	tile := view tiles detect: [:each | each key kind == #class and: [(view storeysOf: each key) notEmpty]].
	method := (view storeysOf: tile key) first.
	self assert: tile value equals: (view rectForNode: method).
	self assert: tile value equals: (view rectForNode: method parent).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:44'
}
SWAXRCodeViewTest >> testEveryFlatReachesFrontAndBack [
	(view tiles select: [:each | each key kind == #class]) do: [:tile |
		(view layersOf: tile key) do: [:category |
			(view flatsOf: category in: tile value) do: [:flat |
				self assert: tile value top equals: flat value top.
				self assert: tile value bottom equals: flat value bottom]]].
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:37'
}
SWAXRCodeViewTest >> testFlatsFillTheirFootprint [
	| tile category flats area |
	tile := view tiles detect: [:each | each key kind == #class and: [(view layersOf: each key) notEmpty]].
	category := (view layersOf: tile key) first.
	flats := view flatsOf: category in: tile value.
	self assert: (view flatNodesOf: category) asSet equals: (flats collect: [:each | each key]) asSet.
	flats do: [:each | self assert: (tile value containsRect: (each value insetBy: 0.01))].
	area := flats inject: 0 into: [:sum :each | sum + each value area].
	self assert: area > (tile value area * 0.95).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:27'
}
SWAXRCodeViewTest >> testIsOneOfThePanesCodeViews [
	self assert: #xrCode equals: view codeViewKey.
	self assert: ((SWAPane basicNew codeViewSpecs collect: [:spec | spec first]) includes: #xrCode).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:37'
}
SWAXRCodeViewTest >> testLayersAreTheCategoriesWithMethods [
	(view tiles select: [:tile | tile key kind == #class]) do: [:tile |
		(view layersOf: tile key) do: [:each |
			self assert: #category equals: each kind.
			self assert: (view flatNodesOf: each) notEmpty]].
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:37'
}
SWAXRCodeViewTest >> testPackagesGetAWiderGapThanClasses [
	| package class |
	package := view tiles detect: [:each | each key kind == #package].
	class := view tiles detect: [:each | each key kind == #class].
	self assert: (view tileGapFor: package key) > (view tileGapFor: class key).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:10'
}
SWAXRCodeViewTest >> testRevisionMovesWithLayoutAndColour [
	| before |
	before := view revision.
	view colorMode: #loc.
	self assert: view revision > before.
	before := view revision.
	view invalidateLayout; ensureLayout.
	self assert: view revision > before.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:10'
}
SWAXRCodeViewTest >> testStoreysAreTheMethodsOfAClass [
	(view tiles select: [:tile | tile key kind == #class]) do: [:tile | | methods |
		methods := OrderedCollection new.
		tile key withAllChildrenDo: [:each | each kind == #method ifTrue: [methods add: each]].
		self assert: methods asArray equals: (view storeysOf: tile key) asArray].
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:10'
}
SWAXRCodeViewTest >> testTilesStopAtClasses [
	self assert: (view tiles anySatisfy: [:tile | tile key kind == #class]).
	self deny: (view tiles anySatisfy: [:tile | #(#category #method #comment) includes: tile key kind]).
]
