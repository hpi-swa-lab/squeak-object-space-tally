Class {
	#name : #SRGCStatsTest,
	#superclass : #TestCase,
	#instVars : [
		'stats',
		'camera'
	],
	#category : #'SWA-GCStats-Tests'
}

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> finishAligning [
	[stats alignmentTween isStepping] whileTrue: [stats alignmentTween step: 0.1].
]

{
	#category : #helpers,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> quadNormal [
	| quad |
	quad := stats children detect: [:each | each isKindOf: SRMeshObject].
	^ quad globalTransform localDirToGlobal: Vector3 up
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> setUp [
	super setUp.
	camera := 0 @ 1.6m @ 0.
	stats := SRGCStats new
		globalTranslation: 1m @ 3.5m @ -2m;
		globalRotation: (Quaternion angle: 30 axis: Vector3 forward) * (Quaternion angle: 50 axis: Vector3 right);
		yourself.
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> tearDown [
	stats remove.
	super tearDown.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> testCanBeGrabbed [
	self assert: stats canGrab.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> testGrabbingAgainStopsAligning [
	stats alignTowards: camera.
	stats alignmentTween step: 0.1.
	stats startGrabbing: nil.
	self deny: stats alignmentTween isStepping.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> testReleasingOutsideAWorldIsHarmless [
	stats startGrabbing: nil; stopGrabbing: nil.
	self deny: stats alignmentTween isStepping.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> testReleasingTurnsTheFrontToTheCamera [
	stats alignTowards: camera.
	self finishAligning.
	self assert: ((self quadNormal dot: (camera - stats globalTranslation) normalized) closeTo: 1).
	self assert: (stats right y closeTo: 0).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:57'
}
SRGCStatsTest >> testStepMeasuresFramesInMilliseconds [
	stats step: 0.0125; step: 0.0125.
	self assert: (stats panel graph rawFps closeTo: 80).
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 11/25/2026 16:45'
}
SRGCStatsTest >> testTheQuadFacesForwardLikeAMorphPanel [
	self assert: ((self quadNormal dot: stats forward) closeTo: 1).
]
