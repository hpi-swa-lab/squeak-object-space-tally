"
The Code Map as a floor plan: tiles stop at classes, whose methods become storeys. In the pane it draws the plan; in XR, SWAPaneXRContainer lays a SWAXRCode built from it in front of the pane. #revision counts the changes the SWAXRCode has to follow.
"
Class {
	#name : #SWAXRCodeView,
	#superclass : #SWACodeTreemapMorph,
	#instVars : [
		'revision'
	],
	#category : #'SWA-CodeMap',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:27'
}
SWAXRCodeView >> codeViewKey [
	^ #xrCode
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:09'
}
SWAXRCodeView >> computeLayout [
	super computeLayout.
	revision := self revision + 1.
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:36'
}
SWAXRCodeView >> flatNodesOf: aCategoryNode [
	^ ((self visibleChildrenOf: aCategoryNode) ifNil: [#()])
		select: [:each | each kind == #method and: [(self layoutSizeOf: each) > 0]]
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:44'
}
SWAXRCodeView >> flatsOf: aCategoryNode in: aRectangle [
	"Strips across the whole depth, in method order and as wide as their size: every flat has a window at the front and at the back, so it can be seen and picked from outside."
	| kids total x |
	kids := self flatNodesOf: aCategoryNode.
	kids isEmpty ifTrue: [^ #()].
	total := kids inject: 0 into: [:sum :each | sum + (self layoutSizeOf: each)].
	x := aRectangle left.
	^ kids asArray collect: [:each | | width strip |
		width := aRectangle width * (self layoutSizeOf: each) / total.
		strip := each -> (Rectangle origin: x @ aRectangle top corner: (x + width) @ aRectangle bottom).
		x := x + width.
		strip]
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:09'
}
SWAXRCodeView >> flushCache [
	super flushCache.
	revision := self revision + 1.
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 16:30'
}
SWAXRCodeView >> layerSizeOf: aCategoryNode [
	^ (self flatNodesOf: aCategoryNode) inject: 0 into: [:sum :each | sum + (self layoutSizeOf: each)]
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:36'
}
SWAXRCodeView >> layersOf: aClassNode [
	"The method categories with methods to show, bottom to top."
	^ ((self visibleChildrenOf: aClassNode) ifNil: [#()])
		select: [:each | each kind == #category and: [(self flatNodesOf: each) notEmpty]]
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:09'
}
SWAXRCodeView >> methodsUnder: aNode into: aCollection [
	(self visibleChildrenOf: aNode) ifNotNil: [:kids |
		kids do: [:each |
			each kind == #method
				ifTrue: [aCollection add: each]
				ifFalse: [self methodsUnder: each into: aCollection]]].
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:42'
}
SWAXRCodeView >> rectForNode: aNode [
	"Methods and categories have no tile in the plan: they show at the nearest tile above them, their class's."
	| each |
	each := aNode.
	[each isNil] whileFalse: [
		(super rectForNode: each) ifNotNil: [:rect | ^ rect].
		each := each parent].
	^ nil
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:09'
}
SWAXRCodeView >> revision [
	^ revision ifNil: [0]
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:09'
}
SWAXRCodeView >> shouldLayoutChildrenOf: aNode [
	((aNode respondsTo: #kind) and: [aNode kind == #class]) ifTrue: [^ false].
	^ super shouldLayoutChildrenOf: aNode
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 16:32'
}
SWAXRCodeView >> showsFloorPlan [
	"In XR the buildings are the view; the plan in the pane is optional."
	^ self valueOfProperty: #showsFloorPlan ifAbsent: [false]
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 16:32'
}
SWAXRCodeView >> showsFloorPlan: aBoolean [
	self setProperty: #showsFloorPlan toValue: aBoolean.
]

{
	#category : #'xr code',
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:09'
}
SWAXRCodeView >> storeysOf: aClassNode [
	"Through #visibleChildrenOf:, so Changes only and a hiding context thin the buildings as they thin the map."
	| methods |
	methods := OrderedCollection new.
	self methodsUnder: aClassNode into: methods.
	^ methods
]

{
	#category : #layout,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:36'
}
SWAXRCodeView >> tileGapFor: aNode [
	(aNode respondsTo: #kind) ifTrue: [aNode kind == #package ifTrue: [^ 6]].
	^ super tileGapFor: aNode
]
