"
The diff of every repository against the image takes seconds to minutes, so it runs in the background. Its window shows that the click took and how far it got; closing the window stops it.
"
Class {
	#name : #SWAUncommittedChangesSearch,
	#superclass : #Model,
	#instVars : [
		'process',
		'status',
		'window',
		'statusMorph',
		'doneBlock'
	],
	#classVars : [
		'Current'
	],
	#category : #'SWA-GitRange',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch class >> current [
	^ Current
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch class >> toggleThen: aBlock [
	"Start the one search the menu offers, or stop it when it is running."
	Current ifNotNil: [:search | ^ search stop].
	Current := self new.
	Current
		whenDone: aBlock;
		start: SWAGitHistory workingCopies.
]

{
	#category : #window,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> closeWindow [
	window ifNotNil: [:open |
		window := nil.
		open delete].
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> finish: aDictionary [
	process isNil ifTrue: [^ self].
	process := nil.
	self closeWindow.
	doneBlock ifNotNil: [:block | block value: aDictionary].
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> isRunning [
	^ process notNil
]

{
	#category : #window,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> openWindow [
	window := SystemWindow labelled: 'Uncommitted changes'.
	window model: self.
	statusMorph := StringMorph contents: ''.
	window addMorph: statusMorph frame: (0 @ 0 corner: 1 @ 1).
	window extent: 360 @ 60.
	window openInWorld.
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> showStatus: aString [
	status := aString.
	Project current addDeferredUIMessage: [
		statusMorph ifNotNil: [:morph | morph contents: 'Diffing ', aString]].
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> start: someWorkingCopies [
	self openWindow.
	self showStatus: 'starting'.
	process := [ | changes |
		changes := SWACodeSnapshot uncommittedChangesIn: someWorkingCopies progress: [:index :name |
			self showStatus: name, ' (', index printString, ' of ', someWorkingCopies size printString, ')'].
		Project current addDeferredUIMessage: [self finish: changes]]
			forkAt: Processor userBackgroundPriority - 1.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> status [
	^ status
]

{
	#category : #running,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> stop [
	process ifNotNil: [:running |
		process := nil.
		running terminate].
	self closeWindow.
	Current == self ifTrue: [Current := nil].
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> whenDone: aBlock [
	"aBlock gets the changes, in the UI process."
	doneBlock := aBlock.
]

{
	#category : #window,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAUncommittedChangesSearch >> windowIsClosing [
	"Closing the window is how the search is stopped from the outside."
	window := nil.
	self stop.
]
