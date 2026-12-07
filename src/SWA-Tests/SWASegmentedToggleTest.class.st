Class {
	#name : #SWASegmentedToggleTest,
	#superclass : #TestCase,
	#instVars : [
		'holder',
		'toggle'
	],
	#category : #'SWA-Tests'
}

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:23'
}
SWASegmentedToggleTest >> setUp [
	holder := ValueHolder new contents: #a; yourself.
	toggle := SWASegmentedToggle new
		target: holder getSelector: #contents setSelector: #contents:;
		segments: {#a -> 'Alpha'. #b -> 'Beta'};
		yourself.
	toggle extent: toggle width @ 30.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:23'
}
SWASegmentedToggleTest >> testClickSetsTheTargetUnlessDisabled [
	| centre |
	centre := toggle left + toggle segmentEdges second + 10 @ toggle center y.
	toggle mouseDown: (MouseButtonEvent new setType: #mouseDown position: centre which: 4 buttons: 4 hand: nil stamp: 0).
	self assert: #b equals: holder contents.
	holder contents: #a.
	toggle target: holder getSelector: #contents setSelector: #contents:.
	toggle enabledSelector: #==.
	toggle mouseDown: (MouseButtonEvent new setType: #mouseDown position: centre which: 4 buttons: 4 hand: nil stamp: 0).
	self assert: #a equals: holder contents.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:40'
}
SWASegmentedToggleTest >> testEachSegmentHasItsOwnBalloon [
	toggle hover: #b hand: nil.
	self assert: 'Beta' equals: toggle balloonText.
	toggle hover: #a hand: nil.
	self assert: 'Alpha' equals: toggle balloonText.
	toggle hover: nil hand: nil.
	self assert: nil equals: toggle balloonText.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:35'
}
SWASegmentedToggleTest >> testIconsReplaceLabels [
	| icon wide |
	wide := toggle width.
	icon := String with: (Character value: 16r25CF).
	toggle icons: (Dictionary new at: #b put: icon; yourself) font: ((TextStyle named: #DejaVuSansMono) fontOfPointSize: 14).
	self assert: icon equals: (toggle textOf: toggle segments second).
	self assert: 'Alpha' equals: (toggle textOf: toggle segments first).
	self assert: toggle width < wide.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWASegmentedToggleTest >> testOuterEndsAreUpright [
	self assert: #a equals: (toggle keyAt: toggle left + 1 @ (toggle top + 1)).
	self assert: #b equals: (toggle keyAt: toggle right - 2 @ (toggle bottom - 1)).
	self assert: toggle left equals: (toggle cornersOf: 1) first x.
	self assert: (toggle cornersOf: 2) second x equals: (toggle cornersOf: 2) third x
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:23'
}
SWASegmentedToggleTest >> testSeparatorsAreSlanted [
	"The point just right of the separator's bottom end is left of it at the top."
	| edge |
	edge := toggle left + toggle segmentEdges second.
	self assert: #b equals: (toggle keyAt: edge + 2 @ (toggle bottom - 1)).
	self assert: #a equals: (toggle keyAt: edge + 2 @ toggle top).
	self assert: #b equals: (toggle keyAt: edge + toggle shift + 2 @ toggle top).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:23'
}
SWASegmentedToggleTest >> testWidthFitsLabelsAndSlant [
	self assert: (toggle segmentEdges last + toggle shift) equals: toggle width.
	toggle slant: 45.
	self assert: 30 equals: toggle shift.
]
