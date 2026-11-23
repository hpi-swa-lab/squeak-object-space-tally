Class {
	#name : #SWAMethodLengthsTest,
	#superclass : #TestCase,
	#instVars : [
		'model'
	],
	#category : #'SWA-Tests'
}

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> lines: anInteger package: aString [
	^ SWAMethodLength new
		methodClass: Object
		selector: #yourself
		lines: anInteger
		bytecodes: anInteger * 3
		package: aString
		category: aString, '-Core'
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> setUp [
	model := SWAMethodLengths on: {
		self lines: 1 package: 'A'.
		self lines: 3 package: 'A'.
		self lines: 5 package: 'A'.
		self lines: 8 package: 'B'.
		self lines: 40 package: 'B'.
		self lines: 900 package: 'C'}.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testAxisMappingRoundTrips [
	#(true false) do: [:log |
		log = model logScale ifFalse: [model toggleLogScale].
		#(1 7 300 901) do: [:length |
			self assert: ((model lengthAt: (model fractionOf: length)) closeTo: length)]].
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testCutAwayReportsTheShareOfRemovedLength [
	| cut |
	model upperCut: 40.
	cut := model cutAway.
	self assert: 0 equals: cut first.
	self assert: 1 equals: cut second.
	self assert: 900 / 957 equals: cut third.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testCutsHideShortAndLongMethods [
	model lowerCut: 3; upperCut: 40.
	self assert: #(3 5 8 40) equals: self visibleLengths.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testExtensionMethodsBelongToTheirPackage [
	| records |
	records := SWAMethodLengthScanner new scanClasses: {Object}.
	self assert: 'Tools' equals: (records detect: [:each | each selector == #inspect]) package.
	self assert: 'Kernel' equals: (records detect: [:each | each selector == #yourself]) package.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testGroupsAreOrderedByTheChosenStatistic [
	self assert: #('C' 'B' 'A') equals: (model groups collect: [:each | each name]).
	model sortBy: #count.
	self assert: 'A' equals: model groups first name.
	model sortBy: #name.
	self assert: #('A' 'B' 'C') equals: (model groups collect: [:each | each name]).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testLinesMatchTheSourceCode [
	| records |
	records := SWAMethodLengthScanner new scanClasses: {SWAMethodLengths. SWAMethodLengthScanner. Object}.
	records do: [:each |
		self
			assert: ((each methodClass compiledMethodAt: each selector) getSource lineCount)
			equals: each lines].
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testSelectingAGroupRestrictsTheVisibleMethods [
	model toggleGroup: 'B'.
	self assert: #(8 40) equals: self visibleLengths.
	self assert: 3 equals: model groups size.
	model toggleGroup: 'B'.
	self assert: 6 equals: model visible size.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testTheCumulativeShareReachesOneAtTheUpperCut [
	self assert: 1.0 @ 1.0 equals: (model fractionsAtMost: model upperCut).
	self assert: (1 / 6) asFloat equals: (model fractionsAtMost: 1) x.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testTheHistogramCountsEveryVisibleMethod [
	#(true false) do: [:log |
		log = model logScale ifFalse: [model toggleLogScale].
		#(1 4 50) do: [:bins | | data |
			data := model histogramFor: bins.
			self assert: data first size - 1 equals: data second size.
			self assert: 6 equals: (data second inject: 0 into: [:sum :each | sum + each])]].
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testTheListShowsTheLongestFirstAndHonoursTheBin [
	self assert: 900 equals: model listed first lines.
	model toggleRange: (3 to: 8).
	self assert: #(8 5 3) equals: (model listed collect: [:each | each lines]).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testTheMetricSwitchesToBytecodes [
	model upperCut: 40.
	model metric: #bytecodes.
	self assert: 2700 equals: model upperCut.
	self assert: #(3 9 15 24 120 2700) equals: (model visible collect: [:each | each bytecodes]).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> testTheUpperCutFollowsTheScopeUntilMoved [
	self assert: 900 equals: model upperCut.
	model scope: 'A, B'.
	self assert: 40 equals: model upperCut.
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 11/23/2026 10:55'
}
SWAMethodLengthsTest >> visibleLengths [
	^ model visible collect: [:each | each lines]
]
