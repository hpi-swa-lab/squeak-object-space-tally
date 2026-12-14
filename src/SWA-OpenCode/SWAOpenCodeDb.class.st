"
A STRICTLY READ-ONLY window onto an opencode store (the `opencode.db` SQLite
file under `~/.local/share/opencode`).

Read-only is not politeness, it is a requirement: this database belongs to a
live process that may be running right now, and SQLite's default
`sqlite3_open` would happily create/rewrite the `-wal` and `-shm` sidecars.
So the connection is opened through `sqlite3_open_v2` with
SQLITE_OPEN_READONLY (see `SqliteLibrary>>openReadOnly:`, an extension method
of this package); any statement that would write fails with
'attempt to write a readonly database'.

The default path is the live store. `SWAOpenCodeDb snapshotPath` names a frozen
copy for measurements that have to be reproducible.

SCHEMA. A store can hold both formats, and the queries read both:
	project          id, worktree   -- several ids can share one worktree
	V1 session       id, project_id, parent_id, title, agent, model, directory,
	                 time_created, time_updated, cost, tokens_*, summary_*
	V1 message       id, session_id, time_created, data (JSON, role inside)
	V1 part          id, message_id, session_id, time_created, data (JSON)
	V2 session_v2    as session, plus every session migrated from V1
	V2 session_message  id, session_id, type (user, assistant, idle, ...), data;
	                 early V2 builds keep the parts in data.content
	V2 session_part  message_id, ordinal, session_id, type, data

V2 copied the V1 messages into session_message under the same ids; those are
read from V1 (#newV2Messages:). The public queries answer V1-shaped rows either
way, so the callers do not know which format a part came from.

Everything interesting about a tool call lives inside the part document, which
also carries the tool's ENTIRE output -- a single `read` part can be hundreds of
kilobytes. Two consequences shape every query here:

1. NEVER select a whole part document in a scan. Pull individual fields with
   `json_extract` so SQLite does the projection and only small strings cross
   the FFI boundary.
2. Prefilter V1 parts with `p.data like '{""type"":""tool""%'`. `type` is always the
   first key, so this is a cheap string compare that skips parsing the text and
   step-finish parts entirely. It takes a full scan of the 24k tool parts in
   this project from ~55 s down to ~16 s.

Use one `json_extract(data, path1, path2, ...)` call with MANY paths rather than
many calls with one path each: multiple paths parse the document once and answer
a JSON array, N calls parse it N times.
"
Class {
	#name : #SWAOpenCodeDb,
	#superclass : #Object,
	#instVars : [
		'path',
		'connection',
		'mutex',
		'tables'
	],
	#category : #'SWA-OpenCode',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb class >> default [
	^ self onPath: self defaultPath
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:32'
}
SWAOpenCodeDb class >> defaultPath [
	"The live store, so the views show the sessions you actually just had.

	Safe to read while opencode is running ONLY because the store is in WAL mode, where
	readers and writers do not block each other. Under SQLite's default rollback journal
	a full scan would hold a SHARED lock and opencode's commits would start failing with
	SQLITE_BUSY. Note also that a read-only connection to a WAL database still WRITES
	the -shm file: read-only is a property of our handle, not of the files.

	Use #snapshotPath when a measurement has to be reproducible."
	^ self liveStorePath
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:58'
}
SWAOpenCodeDb class >> labelForPath: aPath [
	^ (self stores detect: [:store | store second = aPath] ifNone: [{aPath}]) first
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:45'
}
SWAOpenCodeDb class >> linuxPathOf: aWindowsPath [
	"The same file as WSL sees it: C:\x becomes /mnt/c/x, \\wsl.localhost\Distro\x becomes /x."
	| slashed |
	slashed := aWindowsPath copyReplaceAll: '\' with: '/'.
	(slashed beginsWith: '//wsl') ifTrue: [
		^ '/' , (((slashed findTokens: '/') allButFirst: 2) joinSeparatedBy: '/')].
	^ '/mnt/' , (slashed first: 1) asLowercase , (slashed allButFirst: 2)
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:11'
}
SWAOpenCodeDb class >> liveStorePath [
	"The real store, written by every running opencode, and now #defaultPath.
	We only ever open it read-only. Windows has no HOME; opencode keeps the store
	under USERPROFILE there, still in .local/share."
	| env base |
	env := [OSProcess thisOSProcess environment] on: Error do: [:e | Dictionary new].
	base := env
		at: 'XDG_DATA_HOME'
		ifAbsent: [(env at: 'HOME' ifAbsent: [env at: 'USERPROFILE' ifAbsent: ['~']]) , '/.local/share'].
	^ (base , '/opencode/opencode.db') copyReplaceAll: '/' with: FileDirectory slash
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb class >> onPath: aFileName [
	^ self new setPath: aFileName
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:51'
}
SWAOpenCodeDb class >> refreshWslCopyThen: aBlock [
	"Copy the WSL store with SQLite's backup, run inside WSL, so the copy is consistent
	while opencode writes. Takes minutes, so it waits in the background; aBlock gets
	nil, or a description of what failed. Older copies go once nothing holds them."
	| dir now target temp process |
	dir := FileDirectory on: self wslCopyDirectory.
	dir assureExistence.
	now := DateAndTime now.
	target := dir fullNameFor: 'wsl-opencode-' , (now asDate yyyymmdd copyWithout: $-) , '-'
		, ((now asTime print24 first: 5) copyWithout: $:) , '.db'.
	temp := target , '.tmp'.
	process := OSProcess command: 'wsl.exe -e sqlite3 -readonly '
		, (self linuxPathOf: self wslStorePath) , ' ".backup ' , (self linuxPathOf: temp) , '"'.
	[| result |
	[process isComplete] whileFalse: [(Delay forSeconds: 1) wait].
	result := [
		process exitStatus = 0
			ifTrue: [
				dir rename: temp toBe: target.
				(dir fileNames select: [:each |
					(each beginsWith: 'wsl-opencode-') and: [(dir fullNameFor: each) ~= target]])
						do: [:each | [dir deleteFileNamed: each] on: Error do: [:e | ]].
				nil]
			ifFalse: ['sqlite3 .backup in WSL exited with ' , process exitStatus printString]]
		on: Error do: [:e | 'refreshing the WSL copy failed: ' , e messageText].
	Project current addDeferredUIMessage: [aBlock value: result]]
		forkAt: Processor userBackgroundPriority.
]

{
	#category : #paths,
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:32'
}
SWAOpenCodeDb class >> snapshotPath [
	"A frozen COPY of the store, taken 2026-07-29. Use it when a measurement has to be
	reproducible -- the live store grows under you between two runs.

		SWAOpenCodeDb onPath: SWAOpenCodeDb snapshotPath"
	^ '/home/jens/Dropbox/tmp/opencode_alto_2026-07-29/opencode/opencode.db'
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:58'
}
SWAOpenCodeDb class >> stores [
	"{label. path} for every store the views can read here: the live one, and on
	Windows the newest local copy of the WSL store."
	| stores |
	stores := OrderedCollection with: {'Windows'. self defaultPath}.
	Smalltalk platformName = 'Win32' ifTrue: [
		self wslCopyPath ifNotNil: [:copy | stores add: {'WSL'. copy}]].
	^ stores asArray
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:51'
}
SWAOpenCodeDb class >> wslCopyDirectory [
	"Local copies of #wslStorePath, made by #refreshWslCopyThen:. Searching the original
	over \\wsl.localhost reads 2.2 GB through the share, about 40 s against 2 s here.
	Kept out of AppData and the opencode folder, which the backups carry."
	^ (OSProcess thisOSProcess environment at: 'USERPROFILE') , '\.cache\swa-opencode'
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:51'
}
SWAOpenCodeDb class >> wslCopyPath [
	"The newest copy, or nil. Each refresh writes a new file: a copy still open in the
	image cannot be deleted or replaced on Windows."
	| dir names |
	dir := FileDirectory on: self wslCopyDirectory.
	dir exists ifFalse: [^ nil].
	names := dir fileNames select: [:each | (each beginsWith: 'wsl-opencode-') and: [each endsWith: '.db']].
	names isEmpty ifTrue: [^ nil].
	^ dir fullNameFor: names asSortedCollection last
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:40'
}
SWAOpenCodeDb class >> wslStorePath [
	"The store of the opencode running inside WSL, seen from the Windows image."
	^ '\\wsl.localhost\Ubuntu\home\jens\.local\share\opencode\opencode.db'
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> adaptV2ToolFields: anArray [
	"V2 calls the file of read, edit and write path, a name grep and glob use for a
	directory."
	(#('read' 'edit' 'write') includes: (anArray at: 1)) ifFalse: [anArray at: 5 put: nil].
	^ anArray
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> aliasIn: aString before: anIndex [
	"The name assigned in name = tools.ns, or nil."
	| j end |
	j := anIndex - 1.
	[j > 0 and: [(aString at: j) isSeparator]] whileTrue: [j := j - 1].
	(j > 1 and: [(aString at: j) = $= and: [('=!<>' includes: (aString at: j - 1)) not]])
		ifFalse: [^ nil].
	j := j - 1.
	[j > 0 and: [(aString at: j) isSeparator]] whileTrue: [j := j - 1].
	end := j.
	[j > 0 and: [(aString at: j) isAlphaNumeric or: [(aString at: j) = $_]]] whileTrue: [j := j - 1].
	^ j = end ifFalse: [aString copyFrom: j + 1 to: end]
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:38'
}
SWAOpenCodeDb >> allPartsForProject: aProjectId do: aSevenArgBlock [
	"Evaluate aSevenArgBlock with (partId, sessionId, messageId, timeCreated,
	docPrefix, byteSize, fields) for EVERY part of a project -- not just the tool calls
	#toolPartsForProject:do: returns. `fields` is { messageFields . partFields }:
	{ role . cost . modelID . agent . tokens.total } and { input.class . input.name }.

	NO json_extract OF THE V1 PART DOCUMENT for the type. The document is what makes
	this expensive (a tool part carries whole files), and `type` is always its FIRST
	key -- so a 64-character SUBSTR carries the type and, for a tool part, the tool
	name, read out by #partKindFromPrefix: without parsing anything. For V2 the prefix
	is built, see #v2PrefixOfType:name:.

	Everything else IS extracted, and measured on V1 before it was written:
		role only                       4417 ms
		+ cost, model, agent             4455 ms   (same message parse)
		+ the tool call''s target class   4969 ms
	80128 rows either way."
	| sessions v1 v2Table v2Content v2User |
	sessions := self projectSessionsSql.
	v1 := self hasV1 ifTrue: [
		'select p.id as pid, p.session_id as sid, p.message_id as mid, p.time_created as tc,
			substr(p.data, 1, 64) as prefix, length(p.data) as len,
			json_extract(m.data, ''$.role'', ''$.cost'', ''$.modelID'', ''$.agent'', ''$.tokens.total'') as mjson,
			json_extract(p.data, ''$.state.input.class'', ''$.state.input.name'') as pjson
		 from part p join message m on m.id = p.message_id where p.session_id in ' , sessions].
	self hasV2 ifTrue: [
		self hasV2Parts ifTrue: [v2Table := 'select p.message_id || ''/'' || p.ordinal as pid, p.session_id as sid, p.message_id as mid,
			p.time_created as tc, ' , (self v2PrefixOfType: 'p.type' name: 'json_extract(p.data, ''$.name'')')
			, ' as prefix, length(p.data) as len, ' , (self v2MessageFactsOf: 'm') , ' as mjson,
			json_extract(p.data, ''$.state.input.class'', ''$.state.input.name'') as pjson
		 from session_part p join session_message m on m.id = p.message_id where p.session_id in ' , sessions].
		v2Content := 'select m.id || ''#'' || j.key as pid, m.session_id as sid, m.id as mid,
			ifnull(json_extract(j.value, ''$.time.created''), m.time_created) as tc, '
			, (self v2PrefixOfType: 'json_extract(j.value, ''$.type'')' name: 'json_extract(j.value, ''$.name'')')
			, ' as prefix, length(j.value) as len, m.facts as mjson,
			json_extract(j.value, ''$.state.input.class'', ''$.state.input.name'') as pjson
		 from (select id, session_id, time_created, data, ' , (self v2MessageFactsOf: 'x') , ' as facts
			from session_message x where x.session_id in ' , sessions , ' and x.type = ''assistant'''
			, (self newV2Messages: 'x') , ') m, json_each(m.data, ''$.content'') j'.
		v2User := 'select m.id || ''#text'' as pid, m.session_id as sid, m.id as mid, m.time_created as tc,
			''{"type":"text"'' as prefix, length(json_extract(m.data, ''$.text'')) as len,
			json_array(''user'', null, null, null, null) as mjson, json_array(null, null) as pjson
		 from session_message m where m.session_id in ' , sessions , ' and m.type = ''user'''
			, (self newV2Messages: 'm')].
	^ self
		query: 'select * from (' , (self unionAll: {v1. v2Table. v2Content. v2User}) , ') order by tc'
		args: {aProjectId}
		do: [:pid :sid :mid :tc :prefix :len :mjson :pjson |
			"A brace array, not Array with:...: the class-side constructor stops at SIX
			arguments and this needs seven."
			aSevenArgBlock valueWithArguments: {
				pid. sid. mid. tc. prefix. len.
				{(mjson ifNil: [Array new: 5] ifNotNil: [Json readFrom: mjson readStream]).
				 (pjson ifNil: [Array new: 2] ifNotNil: [Json readFrom: pjson readStream])}}]
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> callIn: aString at: anIndex namespace: aNamespace into: aCollection [
	"Parse op({...}) at anIndex and add it. Answers where scanning continues."
	| op j |
	op := self identifierIn: aString at: anIndex.
	j := self skipBlanksIn: aString at: anIndex + op size.
	(op notEmpty and: [(aString at: j ifAbsent: [nil]) = $(]) ifFalse: [^ anIndex + 1].
	j := self skipBlanksIn: aString at: j + 1.
	aCollection add: {aNamespace. op. (aString at: j ifAbsent: [nil]) = ${
		ifTrue: [self literalArgumentsIn: aString at: j]
		ifFalse: [Dictionary new]}.
	^ j
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:45'
}
SWAOpenCodeDb >> close [
	connection ifNotNil: [:c | c close].
	connection := nil.
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> codeModeCallsIn: aString [
	"{namespace. operation. literal arguments} for every tools.ns.op({...}) written in
	the code of a Code Mode execute call, also through an alias such as
	const w = tools.winsqueak. Arguments computed at run time cannot be recovered and
	are missing from the Dictionary."
	| calls aliases i |
	calls := OrderedCollection new.
	aString ifNil: [^ calls].
	aliases := Dictionary new.
	i := 1.
	[(i := aString indexOfSubCollection: 'tools.' startingAt: i) > 0] whileTrue: [
		| ns j |
		ns := self identifierIn: aString at: i + 6.
		j := i + 6 + ns size.
		ns notEmpty ifTrue: [
			(aString at: j ifAbsent: [nil]) = $.
				ifTrue: [j := self callIn: aString at: j + 1 namespace: ns into: calls]
				ifFalse: [(self aliasIn: aString before: i) ifNotNil: [:alias | aliases at: alias put: ns]]].
		i := j max: i + 1].
	aliases keysAndValuesDo: [:alias :ns |
		| prefix |
		prefix := alias , '.'.
		i := 1.
		[(i := aString indexOfSubCollection: prefix startingAt: i) > 0] whileTrue: [
			| before |
			before := aString at: i - 1 ifAbsent: [$ ].
			i := (before isAlphaNumeric or: [before = $_ or: [before = $.]])
				ifTrue: [i + 1]
				ifFalse: [self callIn: aString at: i + prefix size namespace: ns into: calls]]].
	^ calls
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:40'
}
SWAOpenCodeDb >> connection [
	"Opened lazily, and opened READ-ONLY (see the class comment). Kept open for the
	life of this object because a full-scan analysis issues several statements."
	connection ifNotNil: [^ connection].
	(FileDirectory default fileExists: path)
		ifFalse: [self error: 'No opencode store at ' , path].
	^ connection := SQLiteConnection readOnlyFileNamed: self connectionName
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:51'
}
SWAOpenCodeDb >> connectionName [
	"A store inside WSL, reached from Windows over \\wsl.localhost, cannot be locked from
	here, so it is opened immutable. That skips its -wal file: writes the running
	opencode has not checkpointed yet are missing. A local copy of it never changes, and
	immutable keeps SQLite from creating and holding -shm and -wal files next to it."
	(path beginsWith: '\\wsl') ifTrue: [
		^ 'file://' , (path copyReplaceAll: '\' with: '/') , '?immutable=1'].
	(Smalltalk platformName = 'Win32' and: [path beginsWith: self class wslCopyDirectory]) ifTrue: [
		^ 'file:///' , (path copyReplaceAll: '\' with: '/') , '?immutable=1'].
	^ path
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:38'
}
SWAOpenCodeDb >> countPartsForProject: aProjectId [
	"How many parts #allPartsForProject:do: will deliver. ~300 ms, which is worth paying
	to give it a real progress bar instead of a spinner that cannot say how far along
	it is."
	| sessions n |
	sessions := self projectSessionsSql.
	n := 0.
	self
		query: 'select sum(n) from (' , (self unionAll: {
			self hasV1 ifTrue: ['select count(*) as n from part p where p.session_id in ' , sessions].
			self hasV2Parts ifTrue: ['select count(*) as n from session_part p where p.session_id in ' , sessions].
			self hasV2 ifTrue: ['select ifnull(sum(json_array_length(m.data, ''$.content'')), 0) as n
				from session_message m where m.session_id in ' , sessions
				, ' and m.type = ''assistant''' , (self newV2Messages: 'm')].
			self hasV2 ifTrue: ['select count(*) as n from session_message m where m.session_id in ' , sessions
				, ' and m.type = ''user''' , (self newV2Messages: 'm')]}) , ')'
		args: {aProjectId}
		do: [:c | n := c ifNil: [0]].
	^ n
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> extract: aColumn paths: anArray [
	"One json_extract with many paths parses the document once."
	^ String streamContents: [:s |
		s nextPutAll: 'json_extract('; nextPutAll: aColumn.
		anArray do: [:p | s nextPutAll: ', '''; nextPutAll: p; nextPutAll: ''''].
		s nextPut: $)]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> hasTable: aString [
	"A store written by opencode V2 has session_v2, session_message and session_part;
	one written only by V1 has none of them."
	tables ifNil: [
		| found |
		found := Set new.
		self query: 'select name from sqlite_master where type = ''table''' args: #()
			do: [:name | found add: name].
		tables := found].
	^ tables includes: aString
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> hasV1 [
	^ self hasTable: 'part'
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> hasV2 [
	^ self hasTable: 'session_message'
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:38'
}
SWAOpenCodeDb >> hasV2Parts [
	"Early V2 builds kept every part inside its message; session_part came later."
	^ self hasTable: 'session_part'
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> identifierIn: aString at: anIndex [
	| j |
	j := anIndex.
	[j <= aString size and: [(aString at: j) isAlphaNumeric or: [(aString at: j) = $_]]]
		whileTrue: [j := j + 1].
	^ aString copyFrom: anIndex to: j - 1
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 15:36'
}
SWAOpenCodeDb >> likeEscaped: aString [
	"For like ... escape '\'."
	^ String streamContents: [:s |
		aString do: [:c |
			('\%_' includes: c) ifTrue: [s nextPut: $\].
			s nextPut: c]]
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> literalArgumentsIn: aString at: anIndex [
	"key -> string for the top-level members of the object literal opening at anIndex
	whose value is a string literal. Template strings with substitutions are skipped."
	| args depth key i |
	args := Dictionary new.
	depth := 0.
	i := anIndex.
	[i <= aString size] whileTrue: [
		| c |
		c := aString at: i.
		('''"`' includes: c)
			ifTrue: [
				| literal next |
				literal := self stringLiteralIn: aString at: i.
				i := literal second.
				next := self skipBlanksIn: aString at: i + 1.
				(depth = 1 and: [(aString at: next ifAbsent: [nil]) = $:])
					ifTrue: [key := literal first. i := next]
					ifFalse: [
						(depth = 1 and: [key notNil and: [(literal first includesSubstring: '${') not]])
							ifTrue: [args at: key put: literal first].
						key := nil]]
			ifFalse: [
				(c isLetter or: [c = $_])
					ifTrue: [
						| word next |
						word := self identifierIn: aString at: i.
						next := self skipBlanksIn: aString at: i + word size.
						key := (depth = 1 and: [(aString at: next ifAbsent: [nil]) = $:])
							ifTrue: [word].
						i := key ifNil: [i + word size - 1] ifNotNil: [next]]
					ifFalse: [
						c = ${ ifTrue: [depth := depth + 1. key := nil].
						c = $} ifTrue: [
							depth := depth - 1.
							depth = 0 ifTrue: [^ args].
							key := nil].
						c = $, ifTrue: [key := nil]]].
		i := i + 1].
	^ args
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:37'
}
SWAOpenCodeDb >> messageCountsForProject: aProjectId [
	"sessionId -> {userCount. assistantCount}. V2 also stores idle, system and similar
	events as messages; only user and assistant are counted."
	| d v1 v2 |
	v1 := self hasV1 ifTrue: [
		'select session_id, json_extract(data, ''$.role'') as role from message where session_id in '
			, self projectSessionsSql].
	v2 := self hasV2 ifTrue: [
		'select session_id, type as role from session_message sm where session_id in '
			, self projectSessionsSql , ' and type in (''user'', ''assistant'')' , (self newV2Messages: 'sm')].
	d := Dictionary new.
	self query: 'select session_id, role, count(*) from (' , (self unionAll: {v1. v2}) , ') group by 1, 2'
		args: {aProjectId}
		do: [:sid :role :n |
			| pair |
			pair := d at: sid ifAbsentPut: [Array with: 0 with: 0].
			role = 'user'
				ifTrue: [pair at: 1 put: n]
				ifFalse: [pair at: 2 put: (pair at: 2) + n]].
	^ d
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:37'
}
SWAOpenCodeDb >> messagesForSession: aSessionId do: aTwoArgBlock [
	"Evaluate with (messageId, parsedData) for each message of one session: cost, tokens,
	model, timing and finish reason. V2 messages are given the V1 keys role, modelID,
	providerID and tokens.total, and lose their content, which arrives as parts."
	| v1 v2 |
	v1 := self hasV1 ifTrue: [
		'select id, data, time_created from message where session_id = ?1'].
	v2 := self hasV2 ifTrue: [
		'select id, json_set(json_remove(data, ''$.content''), ''$.role'', type,
			''$.modelID'', json_extract(data, ''$.model.id''),
			''$.providerID'', json_extract(data, ''$.model.providerID''),
			''$.tokens.total'', ' , (self tokensTotalOf: 'data') , ') as data, time_created
		 from session_message sm where session_id = ?1 and type in (''user'', ''assistant'')'
			, (self newV2Messages: 'sm')].
	^ self query: 'select id, data from (' , (self unionAll: {v1. v2}) , ') order by time_created'
		args: {aSessionId}
		do: [:mid :d |
			aTwoArgBlock value: mid value: (d
				ifNil: [Dictionary new]
				ifNotNil: [[Json readFrom: d readStream] on: Error do: [:e | Dictionary new]])]
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 16:03'
}
SWAOpenCodeDb >> mutex [
	^ mutex ifNil: [mutex := Mutex new]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> newV2Messages: anAlias [
	"V2 copied the V1 messages into session_message under the same ids. Those are read
	from V1, where their parts are; from V2 only what V1 does not have."
	^ self hasV1
		ifTrue: [' and not exists (select 1 from message v1 where v1.id = ' , anAlias , '.id)']
		ifFalse: ['']
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:37'
}
SWAOpenCodeDb >> partDataAt: aPartId [
	"The complete JSON document of ONE part, fetched on demand -- this is the only
	place the tool output is ever loaded. A V2 tool document comes in V1 shape, see
	#v1ShapeOf:. Ids: V1 'prt_...', V2 'messageId/ordinal' for session_part,
	'messageId#index' for the content array, 'messageId#text' for a user message."
	| out |
	(aPartId includes: $#) ifTrue: [
		| mid key |
		mid := aPartId copyUpTo: $#.
		key := aPartId copyAfter: $#.
		key = 'text'
			ifTrue: [self
				query: 'select json_object(''type'', ''text'', ''text'', json_extract(data, ''$.text'')) from session_message where id = ?1'
				args: {mid}
				do: [:d | out := d]]
			ifFalse: [self
				query: 'select ' , (self v1ShapeOf: 'd')
					, ' from (select json_extract(data, ''$.content['' || ?2 || '']'') as d from session_message where id = ?1)'
				args: {mid. key asInteger}
				do: [:d | out := d]].
		^ out].
	(aPartId includes: $/) ifTrue: [
		self
			query: 'select ' , (self v1ShapeOf: 'data') , ' from session_part where message_id = ?1 and ordinal = ?2'
			args: {aPartId copyUpTo: $/. (aPartId copyAfter: $/) asInteger}
			do: [:d | out := d].
		^ out].
	self query: 'select data from part where id = ?' args: (Array with: aPartId)
		do: [:d | out := d].
	^ out
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/6/2026 15:28'
}
SWAOpenCodeDb >> partKindFromPrefix: aString [
	"{ type . tool } read straight out of the opening characters of a part document,
	without a JSON parse -- see #allPartsForProject:do: for why.

	Answers nil for a STEP MARKER. Those documents open with `snapshot` or `reason`
	rather than `type`, which makes them free to identify and free to drop: they are
	opencode's framing of a message, not something that happened, and there are two
	per assistant turn."
	| type tool |
	aString ifNil: [^ nil].
	type := self valueAfter: '"type":"' in: aString.
	type ifNil: [^ nil].
	tool := self valueAfter: '"tool":"' in: aString.
	^ {type asSymbol. tool}
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:47'
}
SWAOpenCodeDb >> partsForSession: aSessionId do: aBlock [
	"Metadata for EVERY part of one session -- text, reasoning, tool, step markers --
	in conversation order, with the role of the owning message. The tool OUTPUT is not
	fetched; that stays on demand in #partDataAt:.

	V2 parts come from two places: older V2 builds keep them in the message's content
	array, newer ones in session_part. A V2 user message is not split into parts, its
	text becomes one. Part ids are invented for both, see #partDataAt:.

	length() is the raw document length, which overstates a part by its JSON
	scaffolding -- fine for sizing a box, wrong for anything quantitative."
	| v1 v2Table v2Content v2User |
	v1 := self hasV1 ifTrue: [
		'select p.id as pid, p.message_id as mid, p.time_created as tc, '
			, (self extract: 'p.data' paths: self sessionPartFieldPaths)
			, ' as json, json_extract(m.data, ''$.role'') as role, length(p.data) as len,
			p.time_created as st, 0 as ord
		 from part p join message m on m.id = p.message_id where p.session_id = ?1'].
	self hasV2 ifTrue: [
		self hasV2Parts ifTrue: [v2Table := 'select p.message_id || ''/'' || p.ordinal as pid, p.message_id as mid, p.time_created as tc, '
			, (self extract: 'p.data' paths: self v2SessionPartFieldPaths)
			, ' as json, m.type as role, length(p.data) as len, m.time_created as st, p.ordinal as ord
		 from session_part p join session_message m on m.id = p.message_id where p.session_id = ?1'].
		v2Content := 'select m.id || ''#'' || j.key as pid, m.id as mid,
			ifnull(json_extract(j.value, ''$.time.created''), m.time_created) as tc, '
			, (self extract: 'j.value' paths: self v2SessionPartFieldPaths)
			, ' as json, m.type as role, length(j.value) as len, m.time_created as st, j.key as ord
		 from session_message m, json_each(m.data, ''$.content'') j
		 where m.session_id = ?1 and m.type = ''assistant''' , (self newV2Messages: 'm').
		v2User := 'select m.id || ''#text'' as pid, m.id as mid, m.time_created as tc,
			json_array(''text'', null, null, null, null, json_extract(m.data, ''$.text''),
				null, null, null, null, null, null) as json,
			m.type as role, length(json_extract(m.data, ''$.text'')) as len, m.time_created as st, -1 as ord
		 from session_message m where m.session_id = ?1 and m.type = ''user''' , (self newV2Messages: 'm')].
	^ self
		query: 'select pid, mid, tc, json, role, len from ('
			, (self unionAll: {v1. v2Table. v2Content. v2User}) , ') order by st, ord, pid'
		args: {aSessionId}
		do: [:pid :mid :tc :json :role :len |
			| fields |
			fields := json ifNil: [Array new: 12] ifNotNil: [Json readFrom: json readStream].
			fields size > 12 ifTrue: [fields := self withCodeModeTarget: fields].
			aBlock valueWithArguments: (Array
				with: pid with: mid with: tc with: fields with: role with: len)]
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb >> path [
	^ path
]

{
	#category : #printing,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb >> printOn: aStream [
	super printOn: aStream.
	aStream nextPutAll: ' on '; nextPutAll: (path ifNil: ['<no path>'])
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb >> projectIdForWorktree: aString [
	"Exact match first, then unique substring -- so 'squeak' resolves while
	'/home/jens/lively4/squeak' still wins over '.../squeak-object-space-tally'."
	| all hits |
	all := self projects.
	(all detect: [:p | (p at: 2) = aString] ifNone: [nil])
		ifNotNil: [:p | ^ p first].
	hits := all select: [:p | (p at: 2) includesSubstring: aString caseSensitive: false].
	hits size = 1 ifTrue: [^ hits first first].
	hits isEmpty
		ifTrue: [self error: 'No opencode project matching ' , aString printString]
		ifFalse: [self error: 'Ambiguous worktree ' , aString printString , ': '
			, ((hits collect: [:p | p at: 2]) asArray) printString]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> projectSessionsSql [
	"The session ids of project ?1. Matched through the worktree, because opencode can
	record one worktree under several project ids."
	^ '(select id from ' , self sessionTable
		, ' where project_id in (select id from project where worktree = (select worktree from project where id = ?1)))'
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb >> projects [
	"{ id. worktree } pairs, alphabetically by worktree."
	| out |
	out := OrderedCollection new.
	self query: 'select id, worktree from project order by worktree' args: #()
		do: [:id :wt | out add: {id. wt}].
	^ out asArray
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 16:03'
}
SWAOpenCodeDb >> query: aSqlString args: anArray do: aBlock [
	"Stream the rows of a prepared statement. Note the block-arity rule inherited
	from SqliteLibrary: a block whose numArgs EQUALS the column count receives the
	columns as separate arguments, any other arity receives one SQLiteRecord. So a
	one-column query with a one-argument block gets the raw value, NOT a record --
	the source of a puzzling 'Only integers should be used as indices'."
	"SERIALISED. Once content is fetched on a background process while the UI
	queries too, two processes share one sqlite3*. A statement here is a
	prepare/step*/finalize SEQUENCE in Smalltalk, and Squeak can preempt between
	any two of those sends -- so without this, an interleaving is a matter of
	timing, not of luck. The lock is per connection, which is the granularity
	SQLite itself cares about."
	^ self mutex critical: [
		self connection execute: aSqlString args: anArray do: aBlock]
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeDb >> search: aString limit: anInteger do: aBlock [
	^ self search: aString limit: anInteger newestFirst: true do: aBlock
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 16:03'
}
SWAOpenCodeDb >> search: aString limit: anInteger newestFirst: aBoolean do: aBlock [
	"Evaluate aBlock with (sessionId, partId, millis, snippet, sessionTitle, worktree) for
	the newest, or oldest, parts of any project containing aString, ignoring ASCII case. Reads every
	part document, and the FFI call blocks the VM while SQLite scans."
	| like snippet v1 v2Table v2Content v2User |
	like := ' like ?1 escape ''\'''.
	snippet := [:column |
		'substr(' , column , ', max(1, instr(lower(' , column , '), lower(?2)) - 60), 200)'].
	v1 := self hasV1 ifTrue: [
		'select p.session_id as sid, p.id as pid, p.time_created as tc, '
			, (snippet value: 'p.data') , ' as snip from part p where p.data' , like].
	self hasV2Parts ifTrue: [
		v2Table := 'select p.session_id as sid, p.message_id || ''/'' || p.ordinal as pid, p.time_created as tc, '
			, (snippet value: 'p.data') , ' as snip from session_part p where p.data' , like].
	self hasV2 ifTrue: [
		v2Content := 'select m.session_id as sid, m.id || ''#'' || j.key as pid,
			ifnull(json_extract(j.value, ''$.time.created''), m.time_created) as tc, '
			, (snippet value: 'j.value') , ' as snip
			from session_message m, json_each(m.data, ''$.content'') j
			where m.type = ''assistant'' and m.data' , like , ' and j.value' , like
			, (self newV2Messages: 'm').
		v2User := 'select m.session_id as sid, m.id || ''#text'' as pid, m.time_created as tc, '
			, (snippet value: 'json_extract(m.data, ''$.text'')') , ' as snip
			from session_message m where m.type = ''user'' and json_extract(m.data, ''$.text'')' , like
			, (self newV2Messages: 'm')].
	^ self
		query: 'select h.sid, h.pid, h.tc, h.snip, s.title, pr.worktree from ('
			, (self unionAll: {v1. v2Table. v2Content. v2User})
			, ') h left join ' , self sessionTable , ' s on s.id = h.sid'
			, ' left join project pr on pr.id = s.project_id order by h.tc '
			, (aBoolean ifTrue: ['desc'] ifFalse: ['asc']) , ' limit ?3'
		args: {'%' , (self likeEscaped: aString) , '%'. aString. anInteger}
		do: [:sid :pid :tc :snip :title :worktree |
			aBlock valueWithArguments: {sid. pid. tc. snip. title. worktree}]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> sessionPartFieldPaths [
	^ #('$.type' '$.tool' '$.state.status' '$.state.title'
		'$.state.time.start' '$.text' '$.state.time.end' '$.time.start' '$.time.end'
		'$.state.input.class' '$.state.input.method' '$.state.input.name')
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:37'
}
SWAOpenCodeDb >> sessionRowsForProject: aProjectId do: aBlock [
	"One SQLiteRecord per session. `model` is a JSON blob {id, providerID, variant},
	not a name -- SWAOpenCodeSession unpacks it."
	^ self
		query: 'select id, parent_id, title, directory, agent, model,
			time_created, time_updated, time_compacting,
			cost, tokens_input, tokens_output, tokens_reasoning,
			tokens_cache_read, tokens_cache_write,
			summary_files, summary_additions, summary_deletions
		 from ' , self sessionTable , ' where id in ' , self projectSessionsSql , ' order by time_created'
		args: {aProjectId}
		do: aBlock
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> sessionTable [
	"session_v2 also holds every session migrated from V1."
	^ (self hasTable: 'session_v2') ifTrue: ['session_v2'] ifFalse: ['session']
]

{
	#category : #initialization,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:28'
}
SWAOpenCodeDb >> setPath: aFileName [
	path := aFileName.
	connection := nil
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> skipBlanksIn: aString at: anIndex [
	| j |
	j := anIndex.
	[j <= aString size and: [(aString at: j) isSeparator]] whileTrue: [j := j + 1].
	^ j
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:46'
}
SWAOpenCodeDb >> stringLiteralIn: aString at: anIndex [
	"{contents. index of the closing quote} of the JavaScript string literal opening at
	anIndex. Escapes keep only the escaped character, enough for names."
	| quote out j |
	quote := aString at: anIndex.
	out := WriteStream on: String new.
	j := anIndex + 1.
	[j <= aString size and: [(aString at: j) ~= quote]] whileTrue: [
		(aString at: j) = $\
			ifTrue: [
				j := j + 1.
				j <= aString size ifTrue: [out nextPut: (aString at: j)]]
			ifFalse: [out nextPut: (aString at: j)].
		j := j + 1].
	^ {out contents. j}
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:37'
}
SWAOpenCodeDb >> tokensTotalOf: aColumn [
	"V2 messages have no tokens.total."
	^ 'case when json_extract(' , aColumn , ', ''$.tokens'') is null then null else '
		, ((#('input' 'output' 'reasoning' 'cache.read' 'cache.write') collect: [:k |
			'ifnull(json_extract(' , aColumn , ', ''$.tokens.' , k , '''), 0)']) joinSeparatedBy: ' + ')
		, ' end'
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:29'
}
SWAOpenCodeDb >> toolPartFieldPaths [
	"The `$.`-paths pulled out of every tool part, IN ORDER. They are handed to a
	single json_extract with many paths, which parses the (often huge) document
	ONCE and answers a JSON array -- N single-path calls would parse it N times.

	Deliberately absent: `$.state.output`, `$.state.input.source`,
	`$.state.input.content`, `$.state.metadata.preview`. Those hold whole files and
	whole method bodies; pulling them would move gigabytes across FFI to compute
	nothing. `command` is kept because bash commands are short and naming the
	program run is most of what a bash call means."
	^ #('$.tool' '$.state.status' '$.state.time.start' '$.state.time.end'
		'$.state.input.filePath' '$.state.input.class' '$.state.input.method'
		'$.state.input.name' '$.state.input.action' '$.state.input.pattern'
		'$.state.input.command')
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 14:29'
}
SWAOpenCodeDb >> toolPartLikePattern [
	"A single-quoted SQL literal matching the opening of a tool part document.
	Built from Character doubleQuote rather than written inline, because a literal
	double quote inside a Smalltalk method comment would close the comment."
	| q |
	q := String with: $".
	^ '''{' , q , 'type' , q , ':' , q , 'tool' , q , '%'''
]

{
	#category : #querying,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:47'
}
SWAOpenCodeDb >> toolPartsForProject: aProjectId do: aTwoArgBlock [
	"Evaluate aTwoArgBlock with (sessionId, fieldArray) for every tool part of a
	project, where fieldArray holds #toolPartFieldPaths in order (nil for absent).

	The LIKE prefilter on the literal prefix of a V1 tool document is the whole
	performance story: `type` is always the FIRST key of a part document, so this is
	a string compare that skips PARSING every text and step-finish part. Measured on
	the squeak project (24425 tool parts in a 1.4 GB store): 55 s without it, 16 s
	with it. V2 needs no prefilter for session_part, which has a type column."
	| v1 v2Table v2Content |
	v1 := self hasV1 ifTrue: [
		'select 1 as fmt, p.session_id as sid, '
			, (self extract: 'p.data' paths: self toolPartFieldPaths)
			, ' as json from part p where p.session_id in ' , self projectSessionsSql
			, ' and p.data like ' , self toolPartLikePattern].
	self hasV2 ifTrue: [
		self hasV2Parts ifTrue: [v2Table := 'select 2 as fmt, p.session_id as sid, '
			, (self extract: 'p.data' paths: self v2ToolPartFieldPaths)
			, ' as json from session_part p where p.session_id in ' , self projectSessionsSql
			, ' and p.type = ''tool'''].
		v2Content := 'select 2 as fmt, m.session_id as sid, '
			, (self extract: 'j.value' paths: self v2ToolPartFieldPaths)
			, ' as json from session_message m, json_each(m.data, ''$.content'') j
			 where m.session_id in ' , self projectSessionsSql
			, ' and m.type = ''assistant''' , (self newV2Messages: 'm')
			, ' and json_extract(j.value, ''$.type'') = ''tool'''].
	^ self query: (self unionAll: {v1. v2Table. v2Content}) args: {aProjectId} do: [:fmt :sid :json |
		| fields |
		fields := json
			ifNil: [Array new: self toolPartFieldPaths size]
			ifNotNil: [Json readFrom: json readStream].
		fmt = 2
			ifTrue: [(self v2ToolFieldsFrom: fields) do: [:each | aTwoArgBlock value: sid value: each]]
			ifFalse: [aTwoArgBlock value: sid value: fields]]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> unionAll: anArray [
	"Branches for tables this store lacks are nil."
	^ (anArray reject: [:each | each isNil])
		inject: nil
		into: [:sql :each | sql ifNil: [each] ifNotNil: [sql , ' union all ' , each]]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> v1ShapeOf: aColumn [
	"A V2 tool document with the fields #renderDocument: reads: tool, and output and
	error as text."
	^ 'case when json_extract(' , aColumn , ', ''$.type'') = ''tool'' then json_set(' , aColumn
		, ', ''$.tool'', json_extract(' , aColumn , ', ''$.name'')'
		, ', ''$.state.output'', (select group_concat(json_extract(c.value, ''$.text''), char(10)) from json_each('
			, aColumn , ', ''$.state.content'') c)'
		, ', ''$.state.error'', ifnull(json_extract(' , aColumn , ', ''$.state.error.message''), json_extract('
			, aColumn , ', ''$.state.error''))) else ' , aColumn , ' end'
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> v2MessageFactsOf: anAlias [
	"The V2 spelling of the message fields #allPartsForProject:do: extracts from V1."
	^ 'json_array(' , anAlias , '.type, json_extract(' , anAlias , '.data, ''$.cost''), json_extract('
		, anAlias , '.data, ''$.model.id''), json_extract(' , anAlias , '.data, ''$.agent''), '
		, (self tokensTotalOf: anAlias , '.data') , ')'
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:35'
}
SWAOpenCodeDb >> v2PrefixOfType: aTypeSql name: aNameSql [
	"What #partKindFromPrefix: reads from the opening of a V1 document. V2 puts the
	long call id before the tool name, so it is built instead of cut out."
	^ '''{"type":"'' || ' , aTypeSql , ' || ''"'' || ifnull('',"tool":"'' || ' , aNameSql , ' || ''"'', '''')'
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:47'
}
SWAOpenCodeDb >> v2SessionPartFieldPaths [
	"#sessionPartFieldPaths, position by position. A V2 tool times itself with ran and
	completed, a reasoning block with created and completed. The extra code is
	read by #partsForSession:do:."
	^ #('$.type' '$.name' '$.state.status' '$.state.title'
		'$.time.ran' '$.text' '$.time.completed' '$.time.created' '$.time.completed'
		'$.state.input.class' '$.state.input.method' '$.state.input.name'
		'$.state.input.code')
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:47'
}
SWAOpenCodeDb >> v2ToolFieldsFrom: anArray [
	"One row per call made inside a Code Mode execute, so those show their class and
	method like the direct tool calls of V1. An evaluate shows its expression."
	| fields calls |
	fields := self adaptV2ToolFields: (anArray copyFrom: 1 to: self toolPartFieldPaths size).
	fields first = 'execute' ifFalse: [^ {fields}].
	calls := self codeModeCallsIn: (anArray at: self toolPartFieldPaths size + 1).
	calls isEmpty ifTrue: [^ {fields}].
	^ calls collect: [:call |
		| args f |
		args := call third.
		f := fields copy.
		f at: 1 put: call first , '_' , call second.
		f at: 5 put: nil.
		f at: 6 put: (args at: 'class' ifAbsent: [nil]).
		f at: 7 put: (args at: 'method' ifAbsent: [nil]).
		f at: 8 put: (args at: 'name' ifAbsent: [nil]).
		f at: 9 put: (args at: 'action' ifAbsent: [nil]).
		f at: 10 put: nil.
		f at: 11 put: (args at: 'expression' ifAbsent: [nil]).
		f]
]

{
	#category : #schema,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:47'
}
SWAOpenCodeDb >> v2ToolPartFieldPaths [
	"#toolPartFieldPaths, position by position. See #adaptV2ToolFields: for path;
	the extra code is read by #v2ToolFieldsFrom:."
	^ #('$.name' '$.state.status' '$.time.ran' '$.time.completed'
		'$.state.input.path' '$.state.input.class' '$.state.input.method'
		'$.state.input.name' '$.state.input.action' '$.state.input.pattern'
		'$.state.input.command' '$.state.input.code')
]

{
	#category : #querying,
	#'squeak_changestamp' : 'MCPServer 8/6/2026 15:28'
}
SWAOpenCodeDb >> valueAfter: aKey in: aString [
	"The JSON string value following aKey, or nil. Deliberately naive: it is applied
	only to the first 64 characters of a document whose shape we know, where the
	value cannot contain an escaped quote. Anything more would be a JSON parser,
	which is exactly the cost this avoids."
	| i j |
	i := aString indexOfSubCollection: aKey startingAt: 1.
	i = 0 ifTrue: [^ nil].
	i := i + aKey size.
	j := aString indexOf: $" startingAt: i ifAbsent: [0].
	j = 0 ifTrue: [^ nil].
	^ aString copyFrom: i to: j - 1
]

{
	#category : #'code mode',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 14:47'
}
SWAOpenCodeDb >> withCodeModeTarget: anArray [
	"Session part fields of a V2 part, given the class and method of the first call in
	an execute that names one. A box has room for one target."
	| fields |
	fields := anArray copyFrom: 1 to: 12.
	(fields at: 2) = 'execute' ifFalse: [^ fields].
	(self codeModeCallsIn: (anArray at: 13))
		detect: [:call | (call third includesKey: 'class') or: [call third includesKey: 'name']]
		ifFound: [:call |
			fields at: 10 put: (call third at: 'class' ifAbsent: [nil]).
			fields at: 11 put: (call third at: 'method' ifAbsent: [nil]).
			fields at: 12 put: (call third at: 'name' ifAbsent: [nil])]
		ifNone: [].
	^ fields
]
