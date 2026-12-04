"
The git repository a group of packages is committed to, for a map over several repositories. The subject is the repository's name.
"
Class {
	#name : #SWACodeRepositoryNode,
	#superclass : #SWACodeNode,
	#category : #'SWA-Nodes',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 15:00'
}
SWACodeRepositoryNode >> browse [
	^ (SWAGitHistory onWorkingCopyNamed: subject) maxCommits: SWAGitHistory defaultMaxCommits; open
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 15:00'
}
SWACodeRepositoryNode >> buildChildren [
	| root names |
	root := self root.
	names := root packageNamesOfRepository: subject.
	^ ((root childPackageInfosOf: nil)
		select: [:each | names includes: each packageName])
		collect: [:each | SWACodePackageNode on: each parent: self]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 15:00'
}
SWACodeRepositoryNode >> kind [
	"A level of grouping above packages, so it is walked and shown as a package is."
	^ #package
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 15:00'
}
SWACodeRepositoryNode >> markKey [
	"Not just the name: a repository may be named as one of its packages."
	^ 'repository ', subject
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 15:00'
}
SWACodeRepositoryNode >> name [
	^ subject
]
