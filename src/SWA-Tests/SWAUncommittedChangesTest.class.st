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
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 15:01'
}
SWAUncommittedChangesTest >> testPackagesGroupedByRepository [
	| root |
	root := SWACodeRootNode new
		name: 'test';
		addPackages: #('SWA-Base' 'SWA-GitRange' 'SqueakTerminal');
		yourself.
	root repositories: (Dictionary new at: 'tally' put: #('SWA-Base' 'SWA-GitRange'); yourself).
	self assert: #('tally' 'SqueakTerminal') equals: (root children collect: [:each | each name]) asArray.
	self assert: #('SWA-Base' 'SWA-GitRange') equals: (root children first children collect: [:each | each name]) asArray.
	self assert: root == root children first children first root.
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
