"
Image-side cache of method source and meta info (timeStamp, version history), so
the SWA tools read each method from the .sources/.changes files at most once.

Keyed WEAKLY by CompiledMethod identity. Recompiling a method creates a NEW
CompiledMethod, so an entry can never answer stale source; entries of removed or
replaced methods go away with the next GC. It only ever ADDS to what the base
system does -- source pointers, the changes file and the Versions browser are
untouched. All source text of the image is ~33 MB.

Use the class side:
	SWAMethodInfoCache sourceOf: aCompiledMethod.
	SWAMethodInfoCache timeStampOf: aCompiledMethod.
	SWAMethodInfoCache versionCountOf: aCompiledMethod.
	SWAMethodInfoCache batchDuring: [ ... many lookups ... ].
	SWAMethodInfoCache prefetchAll.
	SWAMethodInfoCache reset.

Bulk work belongs inside #batchDuring:, which shares one read-only copy of the
source files instead of opening a fresh one per read (about 10x faster).
"
Class {
	#name : #SWAMethodInfoCache,
	#superclass : #Object,
	#instVars : [
		'entries',
		'mutex'
	],
	#classInstVars : [
		'default'
	],
	#category : #'SWA-Base',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #batching,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> batchDuring: aBlock [
	"Evaluate aBlock with ONE shared read-only copy of the source files for all reads
	inside it. The base system otherwise opens a fresh copy of .sources AND .changes
	for every single method read -- most of the cost of reading source from disk.
	Nests: an enclosing batch (ours or a base-system #cacheDuring:) keeps its copy."
	| files |
	^ aBlock
		on: CurrentReadOnlySourceFiles
		do: [:ex | ex resume: (files ifNil: [files := ex outer])]
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> default [
	^ default ifNil: [default := self new]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> hasSourceOf: aCompiledMethod [
	^ self default hasSourceOf: aCompiledMethod
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> hasTimeStampOf: aCompiledMethod [
	^ self default hasTimeStampOf: aCompiledMethod
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> hasVersionsOf: aCompiledMethod [
	^ self default hasVersionsOf: aCompiledMethod
]

{
	#category : #batching,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> prefetchAll [
	"Read source and timeStamp of every method in the image into the cache (~8 s,
	~33 MB). Optional: everything is filled lazily anyway."
	self prefetchMethods: (Array streamContents: [:s |
		SystemNavigation default allBehaviorsDo: [:b | b methodsDo: [:m | s nextPut: m]]])
]

{
	#category : #batching,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> prefetchMethods: aCollection [
	"Read source and timeStamp of each CompiledMethod in aCollection, in one batch."
	self batchDuring: [
		aCollection do: [:m |
			self sourceOf: m.
			self timeStampOf: m]]
]

{
	#category : #'initialize-release',
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> reset [
	"Drop everything; the next lookups read from the source files again. Needed only
	when the files change UNDER unchanged methods, e.g. after condensing changes."
	default := nil
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> size [
	^ self default size
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> sourceOf: aCompiledMethod [
	^ self default sourceOf: aCompiledMethod
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> timeStampOf: aCompiledMethod [
	^ self default timeStampOf: aCompiledMethod
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> versionCountOf: aCompiledMethod [
	^ self default versionCountOf: aCompiledMethod
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache class >> versionSourcesOf: aCompiledMethod [
	^ self default versionSourcesOf: aCompiledMethod
]

{
	#category : #private,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> existingInfoFor: aCompiledMethod [
	^ mutex critical: [entries at: aCompiledMethod ifAbsent: [nil]]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> hasSourceOf: aCompiledMethod [
	^ (self existingInfoFor: aCompiledMethod) ifNil: [false] ifNotNil: [:info | info source notNil]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> hasTimeStampOf: aCompiledMethod [
	^ (self existingInfoFor: aCompiledMethod) ifNil: [false] ifNotNil: [:info | info timeStamp notNil]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> hasVersionsOf: aCompiledMethod [
	^ (self existingInfoFor: aCompiledMethod) ifNil: [false] ifNotNil: [:info | info versionPointers notNil]
]

{
	#category : #private,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> infoFor: aCompiledMethod [
	^ mutex critical: [entries at: aCompiledMethod ifAbsentPut: [SWAMethodInfo new]]
]

{
	#category : #'initialize-release',
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> initialize [
	super initialize.
	entries := WeakIdentityKeyDictionary new.
	mutex := Mutex new
]

{
	#category : #private,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> scanVersionPointersOf: aCompiledMethod [
	"Walk the method's prior-version chain through the source files, as
	ChangeSet class>>scanVersionsOf:class:meta:category:selector: does, but answering
	bare source pointers and reading through CurrentReadOnlySourceFiles, so a batch
	reuses one file copy instead of opening both files for every method."
	| pointers fileIndex position |
	pointers := OrderedCollection new.
	aCompiledMethod fileIndex = 0 ifTrue: [^ #()].
	fileIndex := aCompiledMethod fileIndex.
	position := aCompiledMethod filePosition.
	[position notNil and: [pointers size < 10000]] whileTrue: [
		| file preamble tokens prevPos prevFileIndex |
		file := CurrentReadOnlySourceFiles at: fileIndex.
		file ifNil: [^ pointers asArray].
		pointers add: (SourceFiles sourcePointerFromFileIndex: fileIndex andPosition: position).
		preamble := [aCompiledMethod getPreambleFrom: file at: (0 max: position - 3)]
			on: Error do: [:e | ''].
		prevPos := nil.
		tokens := (preamble findString: 'methodsFor:' startingAt: 1) > 0
			ifTrue: [[Scanner new scanTokens: preamble] on: Error do: [:e | #()]]
			ifFalse: [#()].
		((tokens size between: 7 and: 8)
			and: [(tokens at: tokens size - 5) = #methodsFor:]) ifTrue: [
				(tokens at: tokens size - 3) = #stamp:
					ifTrue: [
						prevPos := tokens last.
						prevFileIndex := SourceFiles fileIndexFromSourcePointer: prevPos.
						prevPos := SourceFiles filePositionFromSourcePointer: prevPos]
					ifFalse: [
						prevPos := tokens at: tokens size - 2.
						prevFileIndex := tokens last].
				(prevPos = 0 or: [prevFileIndex = 0]) ifTrue: [prevPos := nil]].
		position := prevPos.
		fileIndex := prevFileIndex].
	^ pointers asArray
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> size [
	^ mutex critical: [entries size]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> sourceOf: aCompiledMethod [
	"The method's source string (Squeak line endings), read once. Falls back to the
	decompiled source like the base system when no source is available."
	| info |
	aCompiledMethod ifNil: [^ ''].
	info := self infoFor: aCompiledMethod.
	^ info source ifNil: [ | src |
		src := [(aCompiledMethod
				getSourceFor: aCompiledMethod selector
				in: aCompiledMethod methodClass) asString withSqueakLineEndings]
			on: Error do: [:e | ''].
		info source: src.
		src]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> timeStampOf: aCompiledMethod [
	"The method's stamp ('<initials> <date> <time>'), read once; '' when it has none."
	| info |
	aCompiledMethod ifNil: [^ ''].
	info := self infoFor: aCompiledMethod.
	^ info timeStamp ifNil: [ | stamp |
		stamp := ([aCompiledMethod timeStamp] on: Error do: [:e | nil]) ifNil: [''].
		info timeStamp: stamp.
		stamp]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> versionCountOf: aCompiledMethod [
	"How many versions of the method the .sources/.changes files hold. Same number as
	the Versions browser shows."
	^ (self versionPointersOf: aCompiledMethod) size
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> versionPointersOf: aCompiledMethod [
	"Source pointers of every logged version of the method, newest first, read once."
	| info |
	aCompiledMethod ifNil: [^ #()].
	info := self infoFor: aCompiledMethod.
	^ info versionPointers ifNil: [ | pointers |
		pointers := self class batchDuring: [self scanVersionPointersOf: aCompiledMethod].
		info versionPointers: pointers.
		pointers]
]

{
	#category : #queries,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfoCache >> versionSourcesOf: aCompiledMethod [
	"The source of every logged version, newest first, read once."
	| info pointers |
	aCompiledMethod ifNil: [^ #()].
	pointers := self versionPointersOf: aCompiledMethod.
	info := self infoFor: aCompiledMethod.
	^ info versionSources ifNil: [ | sources |
		sources := self class batchDuring: [
			pointers collect: [:ptr |
				([(RemoteString
					newFileNumber: (SourceFiles fileIndexFromSourcePointer: ptr)
					position: (SourceFiles filePositionFromSourcePointer: ptr)) string]
						on: Error do: [:e | nil]) ifNil: ['']]].
		info versionSources: sources.
		sources]
]
