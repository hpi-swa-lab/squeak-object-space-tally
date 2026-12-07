"
One choice out of a few, as a single compact control: segments with slanted separators instead of a row of buttons. Reads the choice from its target when drawn, so it cannot fall out of step with other buttons for the same choice.
"
Class {
	#name : #SWASegmentedToggle,
	#superclass : #Morph,
	#instVars : [
		'target',
		'getSelector',
		'setSelector',
		'enabledSelector',
		'segments',
		'slant',
		'font',
		'textColor',
		'icons',
		'iconFont',
		'hoverKey'
	],
	#category : #'SWA-Base',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> balloonText [
	^ hoverKey ifNotNil: [(segments detect: [:each | each key = hoverKey] ifNone: [nil]) ifNotNil: [:segment | segment value]]
]

{
	#category : #drawing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWASegmentedToggle >> cornersOf: anIndex [
	"Inner separators slant, the outer ends stand upright."
	| edges left right topLeft topRight bottomRight |
	edges := self segmentEdges.
	left := self left + (edges at: anIndex).
	right := self left + (edges at: anIndex + 1).
	topLeft := anIndex = 1 ifTrue: [left] ifFalse: [left + self shift + 1].
	topRight := right + self shift - 1.
	bottomRight := anIndex = segments size ifTrue: [topRight] ifFalse: [right - 1].
	^ {topLeft @ self top. topRight @ self top. bottomRight @ self bottom. left + (anIndex = 1 ifTrue: [0] ifFalse: [1]) @ self bottom}
]

{
	#category : #drawing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWASegmentedToggle >> drawOn: aCanvas [
	| selected |
	selected := self selectedKey.
	segments doWithIndex: [:segment :index | | corners fill text segmentFont middle |
		corners := self cornersOf: index.
		fill := segment key = selected
			ifTrue: [Color h: 210 s: 0.6 v: 0.7]
			ifFalse: [color].
		(self isEnabled: segment key) ifFalse: [fill := fill alphaMixed: 0.5 with: (Color gray: 0.15)].
		aCanvas
			drawPolygon: corners
			fillStyle: fill
			borderWidth: 1
			borderColor: Color gray.
		text := self textOf: segment.
		segmentFont := self fontOf: segment.
		middle := (corners inject: 0 into: [:sum :each | sum + each x]) / 4.
		aCanvas
			drawString: text
			at: (middle - ((segmentFont widthOfString: text) / 2)) rounded @ (self top + (self height - segmentFont height // 2))
			font: segmentFont
			color: ((self isEnabled: segment key) ifTrue: [textColor] ifFalse: [textColor alpha: 0.4])].
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> enabledSelector: aSelector [
	"Sent with a segment's key; a disabled segment is drawn dim and ignores clicks."
	enabledSelector := aSelector.
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> extent: aPoint [
	"The slant depends on the height."
	super extent: aPoint.
	self fitWidthToHeight.
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> fitWidth [
	font ifNil: [^ self].
	self fitWidthToHeight.
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> fitWidthToHeight [
	| width |
	width := (self segmentWidths inject: 0 into: [:sum :each | sum + each]) + self shift.
	width = self width ifFalse: [super extent: width @ self height].
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> font: aFont color: aColor [
	font := aFont.
	textColor := aColor.
	self fitWidth.
]

{
	#category : #drawing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:34'
}
SWASegmentedToggle >> fontOf: aSegment [
	^ (icons notNil and: [icons includesKey: aSegment key]) ifTrue: [iconFont] ifFalse: [font]
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> handlesMouseDown: anEvent [
	^ true
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> handlesMouseOver: anEvent [
	^ true
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> hover: aKey hand: aHand [
	"The hand cancels a balloon only while #wantsBalloon, so cancel before forgetting the segment."
	aKey = hoverKey ifTrue: [^ self].
	aHand ifNotNil: [aHand removePendingBalloonFor: self].
	hoverKey := aKey.
	(aHand notNil and: [self wantsBalloon]) ifTrue: [aHand triggerBalloonFor: self after: self balloonHelpDelayTime].
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:34'
}
SWASegmentedToggle >> icons: aDictionary font: aFont [
	"key -> a glyph drawn instead of the label; the label is then the segment's balloon."
	icons := aDictionary.
	iconFont := aFont.
	self fitWidth.
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> initialize [
	super initialize.
	segments := #().
	slant := 30.
	font := TextStyle defaultFont.
	textColor := Color black.
	self color: (Color gray: 0.3); borderWidth: 0.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> isEnabled: aKey [
	^ enabledSelector isNil or: [target perform: enabledSelector with: aKey]
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWASegmentedToggle >> keyAt: aPoint [
	"Left of the first separator is the first segment, right of the last the last one, now that the ends stand upright."
	| x edges |
	segments isEmpty ifTrue: [^ nil].
	x := aPoint x - self left - (self shift * (self bottom - aPoint y) / self height).
	edges := self segmentEdges.
	2 to: segments size do: [:index |
		x < (edges at: index) ifTrue: [^ (segments at: index - 1) key]].
	^ segments last key
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> mouseDown: anEvent [
	| key |
	key := self keyAt: anEvent position.
	(key isNil or: [(self isEnabled: key) not]) ifTrue: [^ self].
	target perform: setSelector with: key.
	self changed.
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> mouseEnter: anEvent [
	self hover: (self keyAt: anEvent position) hand: anEvent hand.
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> mouseLeave: anEvent [
	hoverKey := nil.
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> mouseMove: anEvent [
	anEvent anyButtonPressed ifTrue: [^ self].
	self hover: (self keyAt: anEvent position) hand: anEvent hand.
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWASegmentedToggle >> padding [
	^ 10
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> segmentEdges [
	"The bottom x of each separator, relative to the left, both ends included."
	| x |
	x := 0.
	^ {0}, (self segmentWidths collect: [:each | x := x + each])
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:34'
}
SWASegmentedToggle >> segmentWidths [
	^ segments collect: [:each | ((self fontOf: each) widthOfString: (self textOf: each)) + (2 * self padding) + self shift]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:35'
}
SWASegmentedToggle >> segments [
	^ segments
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> segments: someAssociations [
	"key -> label, left to right."
	segments := someAssociations asArray.
	self fitWidth.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> selectedKey [
	^ target ifNotNil: [target perform: getSelector]
]

{
	#category : #geometry,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> shift [
	"How far a separator's top is right of its bottom."
	^ (self height * slant degreesToRadians tan) rounded
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> slant: degrees [
	"Of the separators from the vertical; 0 gives plain buttons."
	slant := degrees.
	self fitWidth.
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWASegmentedToggle >> target: anObject getSelector: aGetter setSelector: aSetter [
	target := anObject.
	getSelector := aGetter.
	setSelector := aSetter.
]

{
	#category : #drawing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:34'
}
SWASegmentedToggle >> textOf: aSegment [
	^ (icons ifNotNil: [icons at: aSegment key ifAbsent: [nil]]) ifNil: [aSegment value]
]

{
	#category : #'event handling',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:39'
}
SWASegmentedToggle >> wantsEveryMouseMove [
	"Each segment has its own balloon."
	^ true
]
