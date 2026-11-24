"
What SWAMethodInfoCache remembers about ONE CompiledMethod: its source, its
timeStamp ('<initials> <date> <time>'), and its version history (source pointers
into .sources/.changes, newest first, plus the version sources once asked for).
Every slot is filled lazily; nil means 'not read yet'.
"
Class {
	#name : #SWAMethodInfo,
	#superclass : #Object,
	#instVars : [
		'source',
		'timeStamp',
		'versionPointers',
		'versionSources'
	],
	#category : #'SWA-Base',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> source [
	^ source
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> source: aString [
	source := aString
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> timeStamp [
	^ timeStamp
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> timeStamp: aString [
	timeStamp := aString
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> versionPointers [
	^ versionPointers
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> versionPointers: anArray [
	versionPointers := anArray
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> versionSources [
	^ versionSources
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAMethodInfo >> versionSources: anArray [
	versionSources := anArray
]
