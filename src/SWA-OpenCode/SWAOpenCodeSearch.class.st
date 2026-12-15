"
Finds a string in every opencode session of the store, across all projects.
"
Class {
	#name : #SWAOpenCodeSearch,
	#superclass : #Model,
	#instVars : [
		'query',
		'hits',
		'selectionIndex',
		'stores',
		'status',
		'oldestFirst'
	],
	#category : #'SWA-OpenCode',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #'class initialization',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch class >> initialize [
	(TheWorldMenu respondsTo: #registerOpenCommand:) ifFalse: [^ self].
	TheWorldMenu unregisterOpenCommandWithReceiver: self.
	TheWorldMenu registerOpenCommand: {
		'SWA Code: OpenCode Search'.
		{self. #open}.
		'Find a string in every opencode session' }.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeSearch class >> limit [
	^ 3000
]

{
	#category : #opening,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch class >> open [
	^ self new open
]

{
	#category : #opening,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch class >> xrMenuOpenSearch: aMenu [
	<xrMenu: #(world tools) label: 'OpenCode Search' priority: 218>
	^ self open
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:45'
}
SWAOpenCodeSearch >> detail [
	| hit |
	selectionIndex = 0 ifTrue: [^ self summary].
	hit := hits at: selectionIndex.
	^ self highlight: (String streamContents: [:s |
		s nextPutAll: ((hit at: 5) ifNil: ['']); cr.
		s nextPutAll: (hit at: 7) first; nextPutAll: '   '; nextPutAll: ((hit at: 6) ifNil: ['']).
		s nextPutAll: '   '; nextPutAll: (hit at: 1); cr.
		s nextPutAll: (self timeOf: hit); nextPutAll: '   part '; nextPutAll: (hit at: 2); cr; cr.
		s nextPutAll: (self render: ((hit at: 7) second partDataAt: (hit at: 2)))])
]

{
	#category : #printing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> highlight: aString [
	| text i |
	text := aString asText.
	query isEmpty ifTrue: [^ text].
	i := 1.
	[(i := aString findString: query startingAt: i caseSensitive: false) > 0] whileTrue: [
		text
			addAttribute: TextEmphasis bold from: i to: i + query size - 1;
			addAttribute: (TextColor color: Color red) from: i to: i + query size - 1.
		i := i + query size].
	^ text
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> initialize [
	super initialize.
	query := ''.
	hits := #().
	selectionIndex := 0.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:45'
}
SWAOpenCodeSearch >> list [
	^ hits collect: [:hit |
		(self stores size > 1 ifTrue: ['[' , (hit at: 7) first , '] '] ifFalse: [''])
			, (self timeOf: hit) , '  ' , (((hit at: 5) ifNil: ['?']) truncateTo: 40)
			, '  ' , (self oneLine: ((hit at: 4) ifNil: ['']))]
]

{
	#category : #menus,
	#'squeak_changestamp' : 'jl-MCPServer 12/14/2026 17:35'
}
SWAOpenCodeSearch >> listMenu: aMenu [
	aMenu
		add: (self oldestFirst ifTrue: ['newest first'] ifFalse: ['oldest first'])
		target: self
		selector: #toggleOrder.
	(selectionIndex > 0 and: [self respondsTo: #openSelectedRecording]) ifTrue: [
		aMenu add: 'open in XR inspector (voice, hand-offs, sessions)' target: self selector: #openSelectedRecording].
	Smalltalk platformName = 'Win32' ifTrue: [
		aMenu add: 'refresh the WSL copy (a few minutes)' target: self selector: #refreshWslCopy].
	^ aMenu
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeSearch >> oldestFirst [
	^ oldestFirst ifNil: [false]
]

{
	#category : #printing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> oneLine: aString [
	"Snippets are cut out of JSON, so line breaks arrive escaped."
	| s |
	s := aString.
	#('\r\n' '\n' '\r' '\t') do: [:escape | s := s copyReplaceAll: escape with: ' '].
	s := s copyReplaceAll: '\"' with: '"'.
	^ (s collect: [:c | c isSeparator ifTrue: [$ ] ifFalse: [c]]) withBlanksTrimmed
]

{
	#category : #opening,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:45'
}
SWAOpenCodeSearch >> open [
	| window field |
	window := SystemWindow labelled: 'opencode search'.
	window model: self.
	field := PluggableTextMorph on: self text: #query accept: #query:.
	field acceptOnCR: true.
	window addMorph: field frame: (0 @ 0 corner: 1 @ 0.06).
	window
		addMorph: (PluggableListMorph on: self list: #list selected: #selectionIndex changeSelected: #selectionIndex: menu: #listMenu:)
		frame: (0 @ 0.06 corner: 1 @ 0.45).
	window
		addMorph: (PluggableTextMorph on: self text: #detail accept: nil)
		frame: (0 @ 0.45 corner: 1 @ 1).
	window openInWorld.
	window extent: (1000 @ 700 min: Display extent - (40 @ 40)).
	^ window
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> query [
	^ query
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> query: aText [
	query := aText asString withBlanksTrimmed.
	self search.
	^ true
]

{
	#category : #searching,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:45'
}
SWAOpenCodeSearch >> refreshWslCopy [
	status := 'Copying the WSL store, started ' , Time now print24 , '. Searching still works meanwhile.'.
	self changed: #detail.
	SWAOpenCodeDb refreshWslCopyThen: [:error |
		stores := nil.
		status := error ifNil: ['WSL copy refreshed ' , Time now print24 , '.'] ifNotNil: [error].
		self changed: #detail].
]

{
	#category : #printing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> render: aJsonString [
	| doc state |
	aJsonString ifNil: [^ '(no longer in the store)'].
	doc := [Json readFrom: aJsonString readStream] on: Error do: [:e | ^ aJsonString].
	state := doc at: 'state' ifAbsent: [nil].
	state ifNil: [^ (doc at: 'text' ifAbsent: [nil]) ifNil: [aJsonString]].
	^ String streamContents: [:s |
		s nextPutAll: 'TOOL '; nextPutAll: (doc at: 'tool' ifAbsent: ['?']) asString; cr; cr.
		s nextPutAll: '--- INPUT ---'; cr.
		(state at: 'input' ifAbsent: [Dictionary new]) keysAndValuesDo: [:key :value |
			s nextPutAll: key; nextPutAll: ': '; nextPutAll: value asString; cr].
		s cr; nextPutAll: '--- OUTPUT ---'; cr.
		s nextPutAll: (state at: 'output' ifAbsent: ['']) asString]
]

{
	#category : #searching,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeSearch >> search [
	| found |
	found := OrderedCollection new.
	query isEmpty ifFalse: [
		Cursor wait showWhile: [
			self stores do: [:store |
				store second search: query limit: self class limit newestFirst: self oldestFirst not
					do: [:sid :pid :tc :snip :title :worktree |
						found add: {sid. pid. tc. snip. title. worktree. store}]]]].
	hits := (found asArray sort: [:a :b |
		| x y |
		x := (a at: 3) ifNil: [0].
		y := (b at: 3) ifNil: [0].
		self oldestFirst ifTrue: [x <= y] ifFalse: [x >= y]])
			first: (found size min: self class limit).
	selectionIndex := 0.
	self changed: #list; changed: #selectionIndex; changed: #detail.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> selectionIndex [
	^ selectionIndex
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> selectionIndex: anInteger [
	selectionIndex := anInteger.
	self changed: #selectionIndex; changed: #detail.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:58'
}
SWAOpenCodeSearch >> stores [
	"{label. db} for every store SWAOpenCodeDb knows here."
	^ stores ifNil: [
		stores := SWAOpenCodeDb stores collect: [:store | {store first. SWAOpenCodeDb onPath: store second}]]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeSearch >> summary [
	^ String streamContents: [:s |
		hits isEmpty
			ifTrue: [s nextPutAll: 'Type a string and press Enter. Searches every session of every project, ignoring case.']
			ifFalse: [
				s print: hits size; nextPutAll: ' hits, '; nextPutAll: (self oldestFirst ifTrue: ['oldest'] ifFalse: ['newest']); nextPutAll: ' first'.
				hits size = self class limit ifTrue: [
					s nextPutAll: ' -- LIMIT REACHED, '; nextPutAll: (self oldestFirst ifTrue: ['newer'] ifFalse: ['older']); nextPutAll: ' hits are not shown']].
		s cr; cr; nextPutAll: 'Stores: '.
		self stores do: [:store | s nextPutAll: store first] separatedBy: [s nextPutAll: ', '].
		Smalltalk platformName = 'Win32' ifTrue: [
			s cr; nextPutAll: 'WSL copy: '.
			SWAOpenCodeDb wslCopyPath
				ifNil: [s nextPutAll: 'none']
				ifNotNil: [:copy | s nextPutAll: (FileDirectory localNameFor: copy)].
			s nextPutAll: '  (right-click the list to refresh it)'].
		status ifNotNil: [s cr; cr; nextPutAll: status]]
]

{
	#category : #printing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeSearch >> timeOf: aHit [
	| t |
	(aHit at: 3) ifNil: [^ '                '].
	t := (DateAndTime fromUnixTime: (aHit at: 3) // 1000) asLocal.
	^ t asDate yyyymmdd , ' ' , (t asTime print24 first: 5)
]

{
	#category : #searching,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeSearch >> toggleOrder [
	oldestFirst := self oldestFirst not.
	self search.
]
