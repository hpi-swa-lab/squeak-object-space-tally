Class {
	#name : #SWAUncommittedChangesTest,
	#superclass : #TestCase,
	#category : #'SWA-Tests'
}

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:21'
}
SWAUncommittedChangesTest >> testNoRepositoriesNoChanges [
	| changes |
	changes := SWACodeSnapshot uncommittedChangesIn: #().
	self assert: (changes at: #kinds) isEmpty.
	self assert: (changes at: #packageNames) isEmpty.
	self assert: (changes at: #snapshot) isNil.
]

{
	#category : #tests,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:21'
}
SWAUncommittedChangesTest >> testShownAsLiveChanges [
	| view |
	view := SWACodeTreemapMorph new.
	view showAllUncommitted: (SWACodeSnapshot uncommittedChangesIn: #()).
	self assert: view isAllUncommitted.
	self assert: view hasLiveChanges.
	self assert: view rangeView == #changes.
]
