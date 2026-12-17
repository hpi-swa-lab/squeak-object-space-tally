"
Shared window chrome for SWA navigable visualizations (treemap, flamegraph, class diagram).

A SWAPane wraps a ""view"" morph and supplies the common UI: header buttons (Back/Browse/Show), breadcrumb, selection-path and meta-info lines, and an optional Shout-highlighted source pane. Views implement the view protocol (breadcrumbString, selectionPathString, metaInfoString, selectedSourceString, zoomOut, browseSelected, navPanel:) and call #refresh after selection/zoom changes.

See squeak-object-space-tally/doc/ for full details.
"
Class {
	#name : #SWAPane,
	#superclass : #Morph,
	#instVars : [
		'view',
		'headerRow',
		'breadcrumbMorph',
		'selectionPathMorph',
		'metaInfoMorph',
		'runInfoMorph',
		'sourceMorph',
		'detailsPane',
		'detailsTitle',
		'sourceRow',
		'coveringTestsPane',
		'coveringTestsTitle',
		'provenanceEntries',
		'provenanceIndex',
		'depthToggle',
		'fullButton',
		'savedWindowFrame',
		'liveTally',
		'coverageCancel',
		'tallyStopPanel',
		'sourceSplitter',
		'coveringTestsColumn',
		'coveringTestsWidth',
		'structureViews',
		'activeStructureKey',
		'searchField',
		'tallyAsDataset',
		'bodyRow',
		'marksPanel',
		'marksList',
		'marksButton',
		'marksSplitter',
		'marksWidth',
		'marksSelectedKeys',
		'marksPrimaryIndex',
		'commentField',
		'commentEditKey',
		'marksTab',
		'marksCollapseTab',
		'sourceTab',
		'sourceCollapseTab',
		'marksDetailsMorph',
		'structureHistory',
		'packagesList',
		'packagesIndex',
		'packagesTitleMorph',
		'packagesHeight',
		'dataRow',
		'dataSplitter',
		'dataTab',
		'dataCollapseTab',
		'leaderPane',
		'followers',
		'following',
		'followButton',
		'followingNow',
		'keyShownInLeader',
		'followedState',
		'marksTitleMorph',
		'reviewedTitleMorph',
		'reviewedList',
		'reviewedPrimaryIndex',
		'reviewedHeight',
		'contextButtons',
		'rangeViewToggle',
		'flapHost'
	],
	#classVars : [
		'CallTallyCounter',
		'CodeMapWorkingSet',
		'LastTallyDoit',
		'LiveRunPane',
		'MarksDirectory',
		'SampleTallyDuration',
		'TopicK',
		'TopicSweeps'
	],
	#category : #'SWA-Base',
	#'squeak_changestamp' : '<historical>'
}

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:13'
}
SWAPane class >> abandonTraceUntilStop: aCoverage [
	"The run window was closed without pressing STOP. Throw the run away, but leave
	NOTHING instrumented: an abandoned trace that keeps its wrappers is how you get a
	permanently slow image and DNUs in unrelated tools weeks later.

	#uninstall is guarded because the window can be closed before the deferred
	instrumentation has run, in which case this SWACoverage never installed anything and
	does not know it."
	[aCoverage isTraceRun ifTrue: [aCoverage uninstall]]
		ensure: [
			SWAMethodWrapper uninstallAllStrayWrappers.
			SWATallyWrapper resetCallTree.
			SWATimingWrapper resetFrames.
			SWATraceWrapper resetTrace]
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:19'
}
SWAPane class >> afterMilliseconds: millis doInUI: aBlock [
	"Evaluate aBlock in the UI process, but not before millis have passed AND not before
	the cycle we were called from has finished drawing.

	Both halves matter. The delay must run in a forked process, because waiting in the
	UI process is the thing we are trying to avoid; the block must then be handed BACK
	to the UI process, because it touches Morphs. And because a deferred message is
	drained at the start of a cycle's step phase, the queue itself is the guarantee that
	the previous cycle's #displayWorldSafely: has already run."
	^ [(Delay forMilliseconds: millis) wait.
		WorldState addDeferredUIMessage: aBlock] fork
]

{
	#category : #generation,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 12:24'
}
SWAPane class >> autoJsonPathFor: aKind [
	"Answer an auto-generated, timestamped JSON path in the default directory for a
	generated dataset of the given kind, e.g. 'swa-coverage-squeak-20260721-122422.json'."
	| t stamp |
	t := DateAndTime now.
	stamp := String streamContents: [:s |
		s << t year printString
		  << (t month printPaddedWith: $0 to: 2)
		  << (t dayOfMonth printPaddedWith: $0 to: 2)
		  << '-'
		  << (t hour printPaddedWith: $0 to: 2)
		  << (t minute printPaddedWith: $0 to: 2)
		  << (t second truncated printPaddedWith: $0 to: 2)].
	^ FileDirectory default fullNameFor: 'swa-', aKind, '-squeak-', stamp, '.json'
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:45'
}
SWAPane class >> codeMapWorkingSet [
	"The package scope the Apps-menu 'SWA Code Map' opens on: a comma-separated list of
	String>>match: globs, e.g. 'Raylib, Morphic, SqueakXR, SWAGame'. This is the WORKING
	SET -- the handful of packages you are currently developing in. The old default was
	'*' (every package in the image), which is slow to build and too coarse to read.

	Change it here, in the Preferences browser (category 'SWA'), or -- the intended way --
	interactively from a live code map: pane menu (hamburger, far left) > Add / Remove
	package, then 'Set as default working set'."
	<preference: 'Code Map working set (packages)'
		category: 'SWA'
		description: 'Comma-separated package globs the SWA Code Map opens on, e.g. ''Raylib, SqueakXR, SWAGame''. Use ''*'' for the whole image.'
		type: #String>
	^ CodeMapWorkingSet ifNil: [self defaultCodeMapWorkingSet]
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane class >> codeMapWorkingSet: aStringOrCollection [
	"Store the working set the Apps-menu code map opens on. Accepts the comma-separated
	glob String or a collection of package names/globs (which is joined for you).
	nil or empty restores #defaultCodeMapWorkingSet."
	| s |
	s := aStringOrCollection isNil
		ifTrue: ['']
		ifFalse: [aStringOrCollection isString
			ifTrue: [aStringOrCollection withBlanksTrimmed]
			ifFalse: [String streamContents: [:st |
				aStringOrCollection do: [:each | st nextPutAll: each asString]
					separatedBy: [st nextPutAll: ', ']]]].
	CodeMapWorkingSet := s isEmpty ifTrue: [nil] ifFalse: [s].
	^ self codeMapWorkingSet
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:45'
}
SWAPane class >> defaultCodeMapWorkingSet [
	"Fallback working set, used until someone stores one. These are the packages this
	image is actually developed in; deliberately NOT '*', which drags in ~400 packages."
	^ 'Raylib, Morphic, SqueakXR, SWAGame'
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 6/29/2026 17:49'
}
SWAPane class >> defaultWindowBounds [
	"Preferred opening bounds for a Code Map window: wide enough for the full button
	bar on one row and tall enough that the wrapped header + info lines + map all
	fit without the visualization overflowing the bottom edge. Clamped up to the
	button-bar minimum width by #enforceMinimumWidthOn:."
	^ 568 @ 205 corner: 1935 @ 1264
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 8/3/2026 17:53'
}
SWAPane class >> defaultXRProfilePackages [
	"Package globs a frame profile instruments unless told otherwise. Note this is
	the whole SqueakXR package, which includes ~30 EXTENSION methods on system
	classes (Morph, Object, Form, Point, UIManager, ...) -- those get wrapped too,
	because the substrate guard in SWACoverage>>methodsForPackages: goes by package
	name, not by the class the method lands on."
	^ #('SqueakXR' 'Raylib'  'SWAGame')
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> enforceMinimumWidthOn: aWindow [
	"Find the SWAPane inside aWindow and have it set the window's minimum width
	to the button bar's natural one-row width (widening the window to it if the
	requested default was narrower). Keeps every opener's explicit #extent: as a
	PREFERRED size that is then clamped up to fit the buttons."
	aWindow allMorphs
		detect: [:m | m isKindOf: SWAPane]
		ifFound: [:p | p enforceMinimumWindowWidth]
		ifNone: []
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:19'
}
SWAPane class >> finishTraceUntilStop: aCoverage panel: aPanel scope: aScopeString [
	"STOP pressed: harvest the run, UNINSTALL, drop the buffers, and open the trace.

	The ensure: is the same full sweep the other collect paths use and is not optional:
	the lanes strongly hold every wrapper they recorded, and each wrapper holds a
	CompiledMethod, so a skipped reset leaves megabytes alive until the next run. The
	span tree survives it -- #collectTrace has already moved it into the SWACoverage,
	which is exactly why #collectTraceRoot is an accessor and not a builder."
	| win |
	"STOP inside the arming window (#openTraceUntilStop holds it back two beats, and a
	big working set takes seconds to select). Nothing is installed and nothing was
	recorded, so say that rather than harvesting a run that never started."
	aCoverage isTraceRun ifFalse: [
		aPanel onClose: nil.
		aPanel closeWindow.
		SWAMethodWrapper uninstallAllStrayWrappers.
		^ UIManager default inform: 'SWA Trace: stopped before the trace was armed -- nothing recorded.'].
	[aCoverage collectTrace. aCoverage uninstall]
		ensure: [
			SWAMethodWrapper uninstallAllStrayWrappers.
			SWATallyWrapper resetCallTree.
			SWATimingWrapper resetFrames.
			SWATraceWrapper resetTrace].
	aPanel onClose: nil.
	aPanel closeWindow.
	win := self
		openTraceOn: aCoverage
		labelled: 'SWA Trace: ', aScopeString
		info: nil.
	win ifNil: [
		UIManager default inform: 'SWA Trace: nothing was recorded.
Nothing in ', aScopeString, ' ran between Start and Stop.'].
	^ win
]

{
	#category : #generation,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 13:40'
}
SWAPane class >> generateSqueakCoverageJson [
	"Apps-menu command: generate SUnit coverage (WITH provenance) over the WHOLE
	image -- instrument every package (glob '*') and run every test (glob '*') --
	writing an auto-named JSON labelled 'squeak'.

	Runs #generateInstrumenting:tests:toFile:forked: with forked: true, which spawns
	a fresh throwaway HEADLESS image via OSProcess (a real OS subprocess): THIS image
	is never touched, so tests that spawn processes / loop forever / pop dialogs
	(DebuggerUnwindBug, InstallerTest, ...) blow up the child, not us. A live
	SWACoverageLogTailer window follows progress. Requires the current image to have
	been SAVED with this code (the child loads the same .image from disk).

	When the child finishes, a standard whole-image Code Map is opened on the result
	and the coverage dataset loaded into it (via the tailer's #onFinish: hook)."
	| path tailer |
	path := self autoJsonPathFor: 'coverage'.
	tailer := SWACoverage
		generateInstrumenting: #('*')
		tests: #('*')
		toFile: path
		forked: true.
	tailer ifNotNil: [
		tailer onFinish: [:ok | ok ifTrue: [self openCodeMapAndLoad: path]]].
	^ tailer
]

{
	#category : #generation,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 13:41'
}
SWAPane class >> generateSqueakDuplicationJson [
	"Apps-menu command: generate a duplication scan over the WHOLE image (all
	packages, glob '*'), writing an auto-named JSON labelled 'squeak'. Forked at
	background priority behind a Stop window so the UI stays live; the panel's stop
	flag aborts the scan and the partial data is still written. Returns the target
	path."
	| globs path panel |
	globs := #('*').
	path := self autoJsonPathFor: 'duplication'.
	panel := SWACoverageRunPanel new
		openInWindowTitled: 'Duplication run -> ', path;
		yourself.
	[ | data |
	  panel status: 'Scanning duplication over all packages...'.
	  data := SWADuplicationData
		generatePackages: globs
		toFile: path
		progress: [:msg | panel status: msg]
		stopIf: [panel stopRequested].
	  panel finishAndClose: 'Done. Wrote duplication -> ', path.
	  "Back on the UI: open a standard whole-image Code Map and load the result."
	  WorldState addDeferredUIMessage: [self openCodeMapAndLoad: path]
	] forkAt: Processor userBackgroundPriority.
	^ path
]

{
	#category : #generation,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 13:41'
}
SWAPane class >> generateSqueakTopicJson [
	"Apps-menu command: fit a Biterm Topic Model over EVERY method in the image
	(k = #topicK, sweeps = #topicSweeps), writing an auto-named JSON labelled
	'squeak'.

	Uses the shared background runner over #onAllMethods (every class/trait, instance
	AND class side -- including unpackaged classes), exactly like
	#generateWholeImageInBackgroundK:sweeps:toFile: but with a #thenDo: continuation:
	it opens a SWACoverageRunPanel, forks the corpus build + Gibbs fit + JSON write
	at userBackgroundPriority (STOP writes the partially-converged model), then on a
	clean finish opens a standard whole-image Code Map and loads the topic dataset."
	| path |
	path := self autoJsonPathFor: 'topics'.
	^ SWABitermTopicModel
		generateInBackground: [SWABitermTopicModel onAllMethods]
		label: 'squeak'
		k: self topicK
		sweeps: self topicSweeps
		toFile: path
		thenDo: [WorldState addDeferredUIMessage: [self openCodeMapAndLoad: path]]
]

{
	#category : #'class initialization',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:13'
}
SWAPane class >> initialize [
	"Register the Apps-menu entry for the code map. The 'SWA ' label prefix
	groups all SWA tools together in the (alphabetically sorted) Apps menu.
	Idempotent: removes any prior entry for this receiver first."
	(TheWorldMenu respondsTo: #registerOpenCommand:) ifFalse: [^ self].
	TheWorldMenu unregisterOpenCommandWithReceiver: self.
	TheWorldMenu registerOpenCommand: {
		'SWA Code Map'.
		{self. #open}.
		'Open a treemap of your working-set packages, down to methods' }.
	TheWorldMenu registerOpenCommand: {
		'SWA Trace (until stop)'.
		{self. #openTraceUntilStop}.
		'Trace the working-set packages until you press Stop, then show the trace' }
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane class >> liveRunPane [
	"The one pane with a live tally, timing or trace run: the wrappers and the trace lanes are global, a second run would sweep the first one's away."
	(LiveRunPane notNil and: [LiveRunPane hasLiveRun not]) ifTrue: [LiveRunPane := nil].
	^ LiveRunPane
]

{
	#category : #'marks files',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane class >> marksDirectory [

	^ (MarksDirectory notNil and: [FileDirectory default directoryExists: MarksDirectory])
		ifTrue: [FileDirectory on: MarksDirectory]
		ifFalse: [FileDirectory default]
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 17:19'
}
SWAPane class >> measureXRFrames: aCount packages: aGlobCollection in: aWorld [
	"Instrument aGlobCollection with timing wrappers, render EXACTLY aCount frames,
	uninstall, answer the SWACoverage.

	MUST be called inside SRWorld>>runBetweenFrames: -- it drives the frames itself
	with #doOneCycle, so the loop has to be blocked, and nothing may render while
	the wrappers are going in.

	Frame-EXACT, not time boxed: no deadline, no polling, no Delay. aCount sends of
	#doOneCycle are aCount frames, and because we ARE the world process for the
	duration, not one extra frame can slip in at either end.

	The wrappers come off in an ensure:, so an error inside a frame still leaves
	nothing instrumented -- a stranded wrapper on the render path would be much
	worse than a lost measurement."
	| cov |
	cov := SWACoverage new
		captureCallTree: true;
		methodsForPackages: aGlobCollection.
	cov instrumentTiming.
	[aCount timesRepeat: [aWorld doOneCycle]]
		ensure: [
			[cov collectTiming. cov uninstall]
				ensure: [
					SWAMethodWrapper uninstallAllStrayWrappers.
					SWATallyWrapper resetCallTree]].
	^ cov
]

{
	#category : #'marks files',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane class >> noteMarksFile: aFullName [

	MarksDirectory := (FileDirectory forFileName: aFullName) fullName.
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane class >> on: aViewMorph [
	"Build a navigation panel wrapping aViewMorph (a treemap/flamegraph morph)."
	^ self new setView: aViewMorph
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane class >> open [
	"Apps-menu action: open the code map on the current WORKING SET (see
	#codeMapWorkingSet), rendered all the way down to methods.

	This used to open on '*' with classes as leaves -- every package in the image. That
	is a slow build and an unreadable map: the packages you care about are a few pixels
	wide next to Etoys and Morphic. Now it opens on the handful of packages you are
	working in, and you edit that set from the map itself (pane menu > Add / Remove
	package > Set as default working set). For the whole image, set the working set to
	'*' or use 'SWAPane openOnPackageNamed: ''*'' leafKind: #class'."
	^ self openOnPackageNamed: self codeMapWorkingSet leafKind: #method
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openByteCompositionOnPackageNamed: aPackageGlob [
	"Byte-composition treemap rendered down to methods (leafKind nil) so the
	per-method doc/string/code bar is visible. See
	#openByteCompositionOnPackageNamed:leafKind:.

	(SWAPane openByteCompositionOnPackageNamed: 'Morphic*')"
	^ self openByteCompositionOnPackageNamed: aPackageGlob leafKind: nil
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openByteCompositionOnPackageNamed: aPackageGlob leafKind: aKindOrNil [
	"Open a BYTE-COMPOSITION code treemap: tiles sized by SOURCE-TEXT byte size and
	COLOURED by the doc/string/code composition bar (teal = documentation,
	amber = string literals, green-gray = code). Size and colour are independent
	live modes (Size / Color context menus): you can keep the byte size and recolour
	by author/kind/recency, or keep any size and turn the composition bar on/off.
	This opener just preselects both.

	aPackageGlob is a String>>match: glob over package names ('Kernel', 'Morphic*',
	'*'). aKindOrNil stops RENDERING at that #kind; nil (recommended for this mode)
	renders down to methods so the per-method bar is visible. The full tree and
	roll-ups are always built.

	The byte analysis (comment / string-literal / rest classification) is cached in
	a weak dictionary keyed on each CompiledMethod, so it is parsed once and reused
	across reopens, self-cleaning when methods are recompiled or removed.

	(SWAPane openByteCompositionOnPackageNamed: 'Kernel' leafKind: nil)
	(SWAPane openByteCompositionOnPackageNamed: '*' leafKind: nil)"
	| root window |
	root := (SWACodeRootNode new)
		name: aPackageGlob;
		weightMetric: #bytes;
		addPackages: aPackageGlob;
		yourself.
	window := root openTreemapLeafKind: aKindOrNil.
	window allMorphs
		detect: [:m | m isKindOf: SWACodeTreemapMorph]
		ifFound: [:tm | tm colorMode: #byteComposition]
		ifNone: [].
	window setLabel: 'Byte Composition Treemap: ', aPackageGlob, '  (sized by source bytes)'.
	^ window
]

{
	#category : #generation,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 13:40'
}
SWAPane class >> openCodeMapAndLoad: aJsonPath [
	"Open a standard whole-image Code Map (glob '*') and load the analysis JSON at
	aJsonPath into it (dispatched by marker: coverage / duplication / topic), so the
	freshly generated dataset shows up as the active color mode. Answers the window.

	Must run on the UI process (opens morphs). Answers nil if the file is missing."
	| window pane |
	(FileDirectory default fileExists: aJsonPath) ifFalse: [^ nil].
	window := self openOnPackageNamed: '*' leafKind: #class.
	pane := window findDeepSubmorphThat: [:m | m isKindOf: SWAPane] ifAbsent: [nil].
	pane ifNil: [^ window].
	pane loadJsonFile: aJsonPath.
	^ window
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openCoverage: aCoverageFileName onPackageNamed: aPackageGlob [
	"Open a coverage-WEIGHTED code treemap: same package -> class -> category ->
	method structure as #openOnPackageNamed:, but tiles are sized by the actual
	covered counts (covering-test count per method, rolled up) instead of LOC.
	Uncovered methods collapse to nothing, so the layout shows -- proportionally --
	what the tests in aCoverageFileName actually exercised, with the usual green/
	blue tint and proportional coverage bars on aggregate tiles.

	aCoverageFileName is a SWACoverageData JSON file (Class>>selector keyed, image-
	independent). aPackageGlob is a String>>match: glob over package names.

	(SWAPane openCoverage: 'morphic-coverage.json' onPackageNamed: '*')
	(SWAPane openCoverage: 'squeak-coverage.json' onPackageNamed: 'Morphic*')"
	^ self openCoverage: aCoverageFileName onPackageNamed: aPackageGlob leafKind: nil
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 6/29/2026 14:37'
}
SWAPane class >> openCoverage: aCoverageFileName onPackageNamed: aPackageGlob leafKind: aKindOrNil [
	"See #openCoverage:onPackageNamed:. Sizes tiles by covering-TEST count. aKindOrNil
	stops RENDERING at that #kind (roll-ups still build over the full tree); nil
	renders down to methods."
	^ self openCoverage: aCoverageFileName onPackageNamed: aPackageGlob
		leafKind: aKindOrNil weightMode: #tests
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openCoverage: aCoverageFileName onPackageNamed: aPackageGlob leafKind: aKindOrNil weightMode: aWeightMode [
	"Coverage-WEIGHTED code treemap. aWeightMode selects the tile-size metric:
	  #tests       -- distinct covering-test count per method (default), or
	  #invocations -- raw call count (how many times each method actually ran).
	#invocations requires data generated by an invocation-counting runner; if the
	file has none (old JSON), we fall back to #tests and say so in the status line.
	aKindOrNil stops RENDERING at that #kind; nil renders down to methods.

	The mode is set as the live #weightMetric (the 'Size' menu shows it ticked), so
	the user can switch among Structure / Methods / LOC / Bytes / call count /
	covering tests in place.

	(SWAPane openCoverage: 'morphic-coverage.json' onPackageNamed: '*'
		leafKind: nil weightMode: #invocations)"
	| data mode root window note label |
	data := SWACoverageData fromFile: aCoverageFileName.
	mode := aWeightMode.
	note := ''.
	(mode == #invocations and: [data hasInvocationData not]) ifTrue: [
		mode := #tests.
		note := ' [no invocation data -- showing test count; re-run coverage to record invocations]'].
	root := (SWACodeRootNode new)
		name: aPackageGlob;
		coverageData: data;
		coverageWeightMode: mode;
		weightMetric: mode;
		addPackages: aPackageGlob;
		yourself.
	window := root openTreemapLeafKind: aKindOrNil.
	window allMorphs
		detect: [:m | m isKindOf: SWACodeTreemapMorph]
		ifFound: [:tm | tm showCoverageData: data weightMode: mode]
		ifNone: [].
	window allMorphs
		detect: [:m | m isKindOf: SWAPane]
		ifFound: [:p |
			p treemapCoverageStatus: 'Coverage (', mode, '-weighted): ',
				data coveredMethodCount printString, ' methods, ',
				data testNames size printString, ' tests', note]
		ifNone: [].
	label := mode == #invocations
		ifTrue: ['  (sized by invocation count)']
		ifFalse: ['  (sized by covering-test count)'].
	window setLabel: 'Coverage Treemap: ', aPackageGlob, label.
	^ window
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openInvocations: aCoverageFileName onPackageNamed: aPackageGlob [
	"Open a coverage treemap sized by RAW INVOCATION COUNT -- how many times each
	method was actually called during the run -- instead of covering-test count.
	Requires data generated by an invocation-counting runner (falls back to test
	count, with a note, for older JSON files).

	(SWAPane openInvocations: 'morphic-coverage.json' onPackageNamed: '*')"
	^ self openCoverage: aCoverageFileName onPackageNamed: aPackageGlob
		leafKind: nil weightMode: #invocations
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openOnPackageNamed: aPackageName [
	"Open a code-structure treemap (package -> classes -> categories -> methods)
	wrapped in a SWAPane. Defaults to #class render depth (Full/nil is omitted
	from the depth cycle -- it tiles the whole tree at once, which is unwieldy on a
	broad glob); cycle deeper/shallower with the Depth button.

	(SWAPane openOnPackageNamed: 'Morphic-Kernel')"
	^ self openOnPackageNamed: aPackageName leafKind: #class
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane class >> openOnPackageNamed: aPackageGlob leafKind: aKindOrNil [
	"Open a code-structure treemap (root -> packages -> classes -> categories ->
	methods) wrapped in a SWAPane, with Back/Browse/Show/Depth/Full chrome.

	aPackageGlob is a String>>match: glob matched against all package names. A plain
	name ('Kernel') simply matches one package; 'Morphic*' or '*' match many; a
	COMMA-SEPARATED list ('Raylib, SqueakXR, SWAGame') matches the union -- that last
	form is the working set the Apps-menu entry opens on. We always build an aggregate
	SWACodeRootNode, so the single- and multi-package cases share one path.

	aKindOrNil stops *rendering* at nodes of that #kind (#package/#class/#category/
	#method); the full tree and all metric roll-ups are still built. nil renders the
	full depth. With a broad glob, #class avoids tiling thousands of method nodes.

	Delegates to SWACodeNode>>openTreemapLeafKind: for the actual build -- that wires
	up the click overlay (select / zoom / explore / context menu), the two-phase
	progress bar, the panel chrome, and the default window bounds.

	(SWAPane openOnPackageNamed: 'Kernel' leafKind: nil)
	(SWAPane openOnPackageNamed: '*' leafKind: #class)"
	| root window |
	root := (SWACodeRootNode new)
		name: aPackageGlob;
		addPackages: aPackageGlob;
		yourself.
	window := root openTreemapLeafKind: aKindOrNil.
	window setLabel: 'Code Treemap: ', aPackageGlob.
	^ window
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:59'
}
SWAPane class >> openOnUncommittedChanges [
	"A code map of exactly the packages with uncommitted changes, in every repository,
	showing those changes. Asked again while it is looking, it stops."
	SWAUncommittedChangesSearch toggleThen: [:changes | self openOnUncommittedChanges: changes].
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 14:57'
}
SWAPane class >> openOnUncommittedChanges: aDictionary [
	| names window |
	names := aDictionary at: #packageNames.
	names isEmpty ifTrue: [
		^ UIManager default inform: ((aDictionary at: #problems) ifEmpty: ['Nothing uncommitted'] ifNotEmpty: [:problems |
			String streamContents: [:stream | problems do: [:each | stream nextPutAll: each] separatedBy: [stream cr]]])].
	window := self
		openOnPackageNamed: (String streamContents: [:stream |
			names do: [:each | stream nextPutAll: each] separatedBy: [stream nextPutAll: ', ']])
		leafKind: #method.
	(window allMorphs detect: [:each | each isKindOf: SWAPane]) view showAllUncommitted: aDictionary.
	^ window
]

{
	#category : #'cross-ref',
	#'squeak_changestamp' : 'MCPServer 6/23/2026 15:37'
}
SWAPane class >> openPanels [
	"All nav panels currently live in the world (still owned by a window/world).
	Discovered live rather than via a registry so closed panels drop out
	automatically."
	^ self allInstances select: [:p | p world notNil]
]

{
	#category : #'marks-show',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:44'
}
SWAPane class >> openPanes [
	"All SWAPane instances that are currently in a live world (open windows)."
	^ self allInstances select: [:p | p world notNil]
]

{
	#category : #topic,
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane class >> openTopics: aTopicFileName onPackageNamed: aPackageGlob [
	"Open a normal (LOC-weighted) code treemap tinted by a Biterm Topic Model.
	Loads an SWATopicData JSON file (Class>>selector keyed, image-independent),
	sets it on the root so #topic color mode paints each method-leaf tile by its
	dominant topic's hue family and each aggregate tile with a topic-mixture bar.

	Generate the file first (whole-image or per-package):
	  (SWABitermTopicModel onPackageNamed: 'Morphic') buildAndRun: 200) writeToFile: 'morphic-topics.json'

	(SWAPane openTopics: 'morphic-topics.json' onPackageNamed: 'Morphic*')"
	| data root window |
	data := SWATopicData new loadFromFile: aTopicFileName.
	root := (SWACodeRootNode new)
		name: aPackageGlob;
		topicData: data;
		addPackages: aPackageGlob;
		yourself.
	window := root openTreemapLeafKind: nil.
	window allMorphs
		detect: [:m | m isKindOf: SWACodeTreemapMorph]
		ifFound: [:tm | tm colorMode: #topic]
		ifNone: [].
	window allMorphs
		detect: [:m | m isKindOf: SWAPane]
		ifFound: [:p |
			p treemapCoverageStatus: 'Topics (BTM): ', data k printString,
				' topics in ', data hueFamilyCount printString, ' hue families, ',
				data methodNames size printString, ' methods']
		ifNone: [].
	window setLabel: 'Topic Treemap: ', aPackageGlob, '  (BTM hue families)'.
	^ window
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:12'
}
SWAPane class >> openTraceOn: aCoverage labelled: aLabel info: anInfoOrNil [
	"Open a FLAME CHART -- not a flamegraph, not a treemap -- on the span tree of a
	COLLECTED trace, in the shared SWAPane chrome. Answers the window, or nil if
	nothing was recorded.

	anInfoOrNil is the header line; nil takes the default, which puts WALL time next to
	the trace summary. Those two must be read together: wall is what the run actually
	cost, the trace covers only the instrumented packages, and the gap between them is
	everything else plus the tracing overhead."
	| chart panel root |
	root := aCoverage collectTraceRoot.
	root ifNil: [^ nil].
	chart := SWATraceMorph on: root.
	chart metaInfo: (anInfoOrNil ifNil: [
		(SWASamplingTallyNode formatMicros: aCoverage wallMicros), ' wall',
		'   ', aCoverage traceStatus,
		'   ', aCoverage resultMap size printString, ' methods called']).
	panel := SWAPane on: chart.
	"Sized before the window enters the world, so the XR SRMorphPanel that
	SRPasteUpMorph>>addedMorph: builds captures the real extent, not a guess."
	^ panel
		openInWindowLabeled: aLabel
		bounds: (((Display extent - (1200 @ 800)) // 2) extent: 1200 @ 800)
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:19'
}
SWAPane class >> openTraceUntilStop [
	"Apps-menu action: trace the WORKING SET until you press Stop, then open the trace
	view on what was recorded. Answers the run panel.

	This is the shortcut the working set makes possible. The old route to a trace was
	'open a code map, wait for it to tile, pick Data > Generate: call trace, press Stop,
	then find Tree > Trace' -- four steps and a treemap you did not want, all of it only
	there to answer the question 'which packages?'. The working set already answers that,
	so the map is not needed and neither is the pane it lived in.

	THE STOP BUTTON GOES UP FIRST, and arming is held back behind it in TWO beats
	(#afterMilliseconds:doInUI:, #traceArmDelayMillis each):

	  window up, status 'Instrumenting...'  ->  beat 1: select methods, set the final
	  status  ->  beat 2: install the wrappers and start recording.

	Why not simply instrument straight away? Two reasons, and only the first is obvious.
	Wrapping a few thousand methods takes a noticeable moment in which Morphic does not
	redraw, so doing it up front leaves the user looking at a frozen image with no way
	to stop what they just started. The second: the working set usually CONTAINS Morphic,
	so whatever the screen is still busy drawing when recording starts lands in the
	trace -- and the first thing anyone would find at the head of their trace would be
	this tool painting its own STOP button. Hence the second beat: the status line is
	written, drawn, and finished with BEFORE the wrappers go in.

	Neither beat can race the STOP button: they arrive as deferred UI messages, so they
	run in the UI process in queue order, and once STOP has closed the panel the guard
	on #world drops any beat still in flight.

	Closing the window instead of pressing STOP abandons the run and uninstalls, so
	instrumentation never lingers."
	| cov panel globs scope |
	scope := self codeMapWorkingSet.
	globs := SWACodeRootNode globsFrom: scope.
	cov := SWACoverage new.
	panel := SWACoverageRunPanel new
		openInWindowTitled: 'SWA Trace -- do the ONE thing, then Stop';
		yourself.
	panel status: 'Instrumenting ', scope, ' ...'.
	panel
		onStop: [self finishTraceUntilStop: cov panel: panel scope: scope];
		onClose: [self abandonTraceUntilStop: cov].
	self afterMilliseconds: self traceArmDelayMillis doInUI: [
		"Gone already? Then #onClose: has run and there is nothing to instrument."
		panel world ifNotNil: [
			SWAMethodWrapper uninstallAllStrayWrappers.
			cov captureCallTree: true; methodsForPackages: globs.
			cov evictAt: 1000.
			panel status: 'Tracing ', cov methods size printString, ' methods in ',
				scope, '. Do the one thing, then press STOP.'.
			self afterMilliseconds: self traceArmDelayMillis doInUI: [
				panel world ifNotNil: [cov instrumentTrace]]]].
	^ panel
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 8/3/2026 18:58'
}
SWAPane class >> openXRFrameFlamegraphOn: aCoverage frames: aCount [
	"Open a flamegraph -- not a treemap -- on the call tree of a frame profile, in
	the shared SWAPane chrome. Answers the window.

	The header carries the two numbers that must be read TOGETHER: wall time of the
	measured frames, and the summed self time attributed to instrumented methods.
	They differ by everything that ran outside the instrumented packages plus the
	tracing overhead itself, and a large gap is information, not an error."
	| flame panel window summedSelf |
	aCoverage collectCallTree ifNil: [^ nil].
	summedSelf := aCoverage selfTimeMap inject: 0 into: [:sum :each | sum + each].
	flame := SWASamplingTallyFlamegraphMorph on: aCoverage collectCallTree.
	flame metaInfo: aCount printString, ' frame(s)',
		'   ', (SWASamplingTallyNode formatMicros: aCoverage wallMicros), ' wall',
		'   ', (SWASamplingTallyNode formatMicros: summedSelf), ' attributed',
		'   ', aCoverage resultMap size printString, ' methods called'.
	panel := SWAPane on: flame.
	"Sized before the window enters the world, so the XR SRMorphPanel that
	SRPasteUpMorph>>addedMorph: builds captures the real extent, not a guess."
	window := panel
		openInWindowLabeled: 'XR Frame Profile: ', aCount printString, ' frame(s)  (',
			(SWASamplingTallyNode formatMicros: aCoverage wallMicros), ')'
		bounds: (((Display extent - (1200 @ 800)) // 2) extent: 1200 @ 800).
	^ window
]

{
	#category : #'xr profiling',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:12'
}
SWAPane class >> openXRFrameTraceOn: aCoverage frames: aCount [
	"Open a FLAME CHART -- not a flamegraph, not a treemap -- on the span tree of a
	frame trace, in the shared SWAPane chrome. Answers the window, or nil if nothing
	was recorded.

	The header carries WALL time next to the trace summary, and they must be read
	together: wall is what the frames actually cost, the trace covers only the
	instrumented packages, and the gap is everything else plus the tracing overhead.
	Truncation, if any, is in the trace summary AND on the lane header -- at frame
	scale it is the likely outcome, not an edge case, so it is said twice."
	^ self
		openTraceOn: aCoverage
		labelled: 'XR Frame Trace: ', aCount printString, ' frame(s)  (',
			(SWASamplingTallyNode formatMicros: aCoverage wallMicros), ')'
		info: aCount printString, ' frame(s)',
			'   ', (SWASamplingTallyNode formatMicros: aCoverage wallMicros), ' wall',
			'   ', aCoverage traceStatus,
			'   ', aCoverage resultMap size printString, ' methods called'
]

{
	#category : #'marks-show',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 13:01'
}
SWAPane class >> paneMatchingProvenance: aProvenanceDict [
	"An already-open SWAPane whose view KIND and root scope match the given provenance
	Dictionary (String->String, or nil), or nil if none. Matches on #viewKind (the
	machine-readable Symbol, compared as a String; falls back to viewClass for older
	records that predate viewKind) and, when present, the scope glob."
	| wantKind wantClass wantScope |
	aProvenanceDict ifNil: [^ nil].
	wantKind := aProvenanceDict at: 'viewKind' ifAbsent: [nil].
	wantClass := aProvenanceDict at: 'viewClass' ifAbsent: [nil].
	wantScope := aProvenanceDict at: 'scopeGlob' ifAbsent: [nil].
	^ self openPanes
		detect: [:p | | v root kindOk |
			v := p view.
			kindOk := wantKind notNil
				ifTrue: [(v respondsTo: #viewKind) and: [v viewKind asString = wantKind]]
				ifFalse: [wantClass isNil or: [v class name asString = wantClass]].
			kindOk
				and: [wantScope isNil
					or: [root := (v respondsTo: #rootNode) ifTrue: [v rootNode] ifFalse: [nil].
						root notNil
							and: [(root respondsTo: #displayName)
								and: [root displayName asString = wantScope]]]]]
		ifNone: [nil]
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:46'
}
SWAPane class >> popUp: aMenu at: aPoint in: aHostMorph [
	"Pop up aMenu as a child of aHostMorph at aPoint (world coordinates), clamped so it cannot escape the host. Answer the menu, or nil if there was nothing to show.
	#popUpAt:forHand:in: clamps against the real world's bounds, not the host's, so it is redone here."
	| delta |
	(aMenu isNil or: [aMenu items isEmpty]) ifTrue: [^ nil].
	aHostMorph world ifNil: [^ nil].
	aMenu popUpAt: aPoint forHand: aHostMorph currentHand in: aHostMorph.
	aMenu owner ifNil: [^ nil].
	delta := aMenu bounds amountToTranslateWithin: aHostMorph bounds.
	delta isZero ifFalse: [aMenu position: aMenu position + delta].
	^ aMenu
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 17:19'
}
SWAPane class >> profileXRFrames: aCount [
	"Profile aCount frames of the running XR world over #defaultXRProfilePackages.

	  (SWAPane profileXRFrames: 1)"
	^ self profileXRFrames: aCount packages: self defaultXRProfilePackages
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 8/11/2026 16:22'
}
SWAPane class >> profileXRFrames: aCount packages: aGlobCollection [
	"Profile exactly aCount frames of the running XR world and open a FLAMEGRAPH on
	the result. The window is opened from the world process once the frames have been
	measured, so nothing useful comes back here.

	  (SWAPane profileXRFrames: 1 packages: #('SqueakXR'))
	  (SWAPane profileXRFrames: 60 packages: #('SqueakXR' 'SWAGame*'))

	Everything -- instrument, the frames, collect, uninstall, open -- happens inside
	SRWorld>>addDeferredFrameMessage:, i.e. in the world process at a frame boundary
	with the render loop blocked. That placement IS the measurement: run from a tool
	process instead (priority 30, below the loop's 40) the install is preempted and
	the loop renders throughout it, so the numbers cover a few hundred frames rather
	than aCount."
	| world |
	world := SRWorld current.
	world ifNil: [^ nil].
	^ world addDeferredFrameMessage: [
		self
			openXRFrameFlamegraphOn: (self measureXRFrames: aCount packages: aGlobCollection in: world)
			frames: aCount.
		 
		]
		
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane class >> refreshDataPanels [
	self allInstancesDo: [:each | each refreshDataPanel].
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:34'
}
SWAPane class >> refreshMorphPanelFor: aMorph [
	"XR only: tell the SRMorphPanel that shows aMorph to re-measure its plane and
	fully repaint its texture.

	Needed as soon as a pop-up or dialog appears as a child (which is the whole
	point of hosting them here rather than in the world): SRMorphTexture is a
	DEPENDENT of the hosted morph and normally repaints from Morphic damage rects,
	but the panel's 3D plane size comes from SRMorphPanel>>setSizeFromPixelsPerMeter:
	and is only recomputed on a #fullTextureUpdate.

	Walks up the owner chain to the morph that actually IS in a panel (a pane is
	usually a submorph of a SystemWindow, and it is the window that got wrapped).
	A no-op on the desktop and on images without SqueakXR loaded."
	| worldClass xrWorld root |
	worldClass := Smalltalk at: #SRWorld ifAbsent: [^ self].
	xrWorld := worldClass current.
	xrWorld ifNil: [^ self].
	root := aMorph.
	[root isInMorphPanel] whileFalse: [
		root := root owner ifNil: [^ self]].
	xrWorld
		allDescendantsSelect: [:obj | obj isMorphPanel and: [obj morph == root]]
		thenDo: [:panel | panel fullTextureUpdate]
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:29'
}
SWAPane class >> sampleTallyDuration [
	"Seconds the external st-spy sampling profiler runs when 'Generate: sample tally'
	is picked in the Data menu. Configurable via the Preferences browser."
	<preference: 'Sample Tally duration (seconds)'
		category: 'SWA'
		description: 'How many seconds the external st-spy sampling profiler runs when generating a Sample Tally dataset from the Code Map Data menu.'
		type: #Number>
	^ SampleTallyDuration ifNil: [10]
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:29'
}
SWAPane class >> sampleTallyDuration: aNumber [
	"Set the Sample Tally profiling duration (seconds). Backs the #sampleTallyDuration
	preference."
	SampleTallyDuration := aNumber
]

{
	#category : #'marks-show',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:45'
}
SWAPane class >> showMarkKey: aMarkKey [
	"Reveal aMarkKey in a real view: reuse an already-open pane of the recorded kind+scope
	if there is one, otherwise best-effort spawn a fresh one from the mark's provenance.
	Then bring its window to the front and select the node (if the view contains it, via
	crossRefKey). Answers the pane, or nil if nothing could be opened."
	| prov pane window |
	aMarkKey ifNil: [^ nil].
	prov := SWAMarkSet default provenanceAt: aMarkKey.
	pane := self paneMatchingProvenance: prov.
	pane ifNil: [
		window := self spawnFromProvenance: prov.
		window ifNil: [^ nil].
		pane := window allMorphs detect: [:m | m isKindOf: SWAPane] ifNone: [nil]].
	pane ifNil: [^ nil].
	pane enclosingWindow ifNotNil: [:w | w activate; comeToFront].
	pane revealMarkKey: aMarkKey.
	^ pane
]

{
	#category : #'marks-show',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:45'
}
SWAPane class >> spawnFromProvenance: aProvenanceDict [
	"BEST-EFFORT open a fresh SWAPane matching the recorded provenance and answer its
	window (or nil if we cannot). We only reliably know the code-structure scope (the
	package glob), so we open a plain code treemap on that glob. Dataset-backed overlays
	(coverage/topic/duplication) can't be rebuilt -- their source file isn't recorded --
	so those degrade to the same structural map, which still contains the marked node.
	Answers the opened window."
	| glob |
	aProvenanceDict ifNil: [^ nil].
	glob := aProvenanceDict at: 'scopeGlob' ifAbsent: [nil].
	glob ifNil: [^ nil].
	^ self openOnPackageNamed: glob leafKind: nil
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:49'
}
SWAPane class >> topicK [
	"Number of topics (k) the Biterm Topic Model fits when 'Generate: topic model' is
	picked in the Data menu. Configurable via the Preferences browser."
	<preference: 'Topic model: number of topics (k)'
		category: 'SWA'
		description: 'How many latent topics the Biterm Topic Model fits when generating a Topic dataset from the Code Map Data menu.'
		type: #Number>
	^ TopicK ifNil: [20]
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:49'
}
SWAPane class >> topicK: aNumber [
	"Set the Topic model topic count (k). Backs the #topicK preference."
	TopicK := aNumber
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:49'
}
SWAPane class >> topicSweeps [
	"Number of Gibbs-sampling sweeps the Biterm Topic Model runs when generating a
	Topic dataset. More sweeps = better convergence but slower. Preferences-configurable."
	<preference: 'Topic model: Gibbs sweeps'
		category: 'SWA'
		description: 'How many Gibbs-sampling sweeps the Biterm Topic Model runs when generating a Topic dataset from the Code Map Data menu. More sweeps converge better but take longer.'
		type: #Number>
	^ TopicSweeps ifNil: [200]
]

{
	#category : #preferences,
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:49'
}
SWAPane class >> topicSweeps: aNumber [
	"Set the Topic model Gibbs sweep count. Backs the #topicSweeps preference."
	TopicSweeps := aNumber
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 18:18'
}
SWAPane class >> traceArmDelayMillis [
	"How long #openTraceUntilStop waits between putting its own UI on screen and arming
	the trace. One Morphic cycle would do at 60 fps; this is three of them, because the
	cost is invisible to the user and the failure it prevents is not -- a trace whose
	first frames are the tool drawing its own STOP button."
	^ 50
]

{
	#category : #'xr profiling',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 13:01'
}
SWAPane class >> traceXRFrames: aCount [
	"Trace aCount frames of the running XR world over #defaultXRProfilePackages.

	  (SWAPane traceXRFrames: 1)"
	^ self traceXRFrames: aCount packages: self defaultXRProfilePackages
]

{
	#category : #'xr profiling',
	#'squeak_changestamp' : 'MCPServer 8/11/2026 16:22'
}
SWAPane class >> traceXRFrames: aCount packages: aGlobCollection [
	"Trace exactly aCount frames of the running XR world and open a FLAME CHART on the
	result. The window is opened from the world process once the frames have been
	traced, so nothing useful comes back here.

	  (SWAPane traceXRFrames: 1 packages: #('SqueakXR'))

	Read alongside #profileXRFrames:packages:, which is the same shape with the same
	placement rules -- everything inside SRWorld>>addDeferredFrameMessage:, in the world
	process, at a frame boundary with the render loop blocked -- and answers the same
	question in the other currency. The profile says which methods a frame spends its
	time in; the trace says what a frame DOES, in order: which call ran twice, where
	the gap was, what the UI process was doing across the same milliseconds.

	The log is unbounded; what bounds it is per-method eviction after
	SWACoverage>>evictAt calls. An evicted method stops appearing and its callees
	reattach one level up, which the window subtitle reports as a count."
	| world |
	world := SRWorld current.
	world ifNil: [^ nil].
	^ world addDeferredFrameMessage: [
		self
			openXRFrameTraceOn: (self traceXRFrames: aCount packages: aGlobCollection in: world)
			frames: aCount]
]

{
	#category : #'xr profiling',
	#'squeak_changestamp' : 'MCPServer 9/21/2026 17:25'
}
SWAPane class >> traceXRFrames: aCount packages: aGlobCollection in: aWorld [
	"Trace twin of #measureXRFrames:packages:in:: instrument aGlobCollection with
	TRACE wrappers, render EXACTLY aCount frames, uninstall, answer the SWACoverage --
	which now carries the individual calls, in order, as well as the totals.

	Same two hard requirements as the timing twin, for the same reasons: it MUST run
	inside SRWorld>>runBetweenFrames:, because it drives the frames itself with
	#doOneCycle (so the loop has to be blocked and nothing may render while the
	wrappers go in), and the wrappers come off in an ensure: (a stranded wrapper on
	the render path is far worse than a lost measurement).

	One requirement of its own: the lanes are freed in that same ensure:, because they
	strongly hold every wrapper they recorded.

	The #yield is SRWorld>>loop's and must stay: a trace whose subject is where the
	gaps go cannot leave out the handover that creates them. Without it the world
	process holds the CPU across the whole run and the Morphic lane comes out empty --
	an artifact of the harness, read as a finding.

	WHY THIS IS THE ONE THAT WANTS FRAME-EXACTNESS MOST. A timing profile of ten
	frames gives you ten frames' worth of averages, and averages survive a stray
	frame. A trace does not average -- it shows the actual sequence -- so an extra
	frame at either end is a visible, misleading extra block. #doOneCycle called from
	the world process is exact: aCount sends are aCount frames."
	| cov |
	cov := SWACoverage new
		captureCallTree: true;
		methodsForPackages: aGlobCollection.
	cov instrumentTrace.
	[aCount timesRepeat: [
		aWorld doOneCycle.
		Processor yield]]
		ensure: [
			[cov collectTrace. cov uninstall]
				ensure: [
					SWAMethodWrapper uninstallAllStrayWrappers.
					SWATallyWrapper resetCallTree.
					SWATraceWrapper resetTrace]].
	^ cov
]

{
	#category : #'class initialization',
	#'squeak_changestamp' : 'MCPServer 6/23/2026 17:52'
}
SWAPane class >> unload [
	"Remove the Apps-menu entry."
	(TheWorldMenu respondsTo: #unregisterOpenCommandWithReceiver:)
		ifTrue: [TheWorldMenu unregisterOpenCommandWithReceiver: self]
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 9/17/2026 17:51'
}
SWAPane class >> xrMenuProfileHundredFrames: aMenu [
	<xrMenu: #(world profile flamegraph) label: '100 frames' priority: 140>
	"A hundred frames. Long enough that anything periodic -- a step that only runs
	every n frames, a GC, a texture re-upload -- shows up at all, which the shorter
	runs can miss entirely.

	The world is frozen for the whole run: the loop is blocked inside the
	between-frame action that drives #doOneCycle itself, so this reads as a hang
	rather than as slow rendering."
	^ self profileXRFrames: 100
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 9/17/2026 17:51'
}
SWAPane class >> xrMenuProfileOneFrame: aMenu [
	<xrMenu: #(world profile flamegraph) label: '1 frame' priority: 110>
	"Profile a single frame and open a flamegraph on it. The menu action runs in the
	world process, so the profile is deferred to the next frame boundary -- which
	also means the frame this menu click is part of is NOT the one measured.
	The pragma is only ever scanned by SRMenuRegistry, so this method is inert in an
	image without SqueakXR."
	^ self profileXRFrames: 1
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 9/17/2026 17:51'
}
SWAPane class >> xrMenuProfileTenFrames: aMenu [
	<xrMenu: #(world profile flamegraph) label: '10 frames' priority: 120>
	"Ten frames: enough that per-frame jitter averages out, still short enough that
	the untimed-eviction-free tracing overhead stays bounded."
	^ self profileXRFrames: 10
]

{
	#category : #'xr frame profiling',
	#'squeak_changestamp' : 'MCPServer 9/17/2026 17:51'
}
SWAPane class >> xrMenuProfileThousandFrames: aMenu [
	<xrMenu: #(world profile flamegraph) label: '1000 frames' priority: 150>
	"A thousand frames. Expect TENS OF SECONDS of a completely frozen world: the
	loop is blocked inside the between-frame action driving #doOneCycle itself, and
	timing wrappers never evict (SWACoverage>>instrumentTiming), so the per-call
	overhead stays for the whole run rather than decaying. On a headset this is a
	hang, not slow rendering -- take it off before pressing this.

	Worth it for the rare-event case: something that fires once in several hundred
	frames is invisible below this scale."
	^ self profileXRFrames: 1000
]

{
	#category : #'xr menu',
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:05'
}
SWAPane class >> xrMenuRecordCodeMapTrace: aMenu [
	<xrMenu: #(world profile) label: 'Code Map trace (record)' priority: 220>
	(SWAPaneXRContainer openWith: [self open])
		ifNotNil: [:container | container paneDo: [:pane | pane recordIntoEmptyTrace]].
]

{
	#category : #'xr menu',
	#'squeak_changestamp' : 'MCPServer 9/21/2026 13:08'
}
SWAPane class >> xrMenuTraceHundredFrames: aMenu [
	<xrMenu: #(world profile trace) label: '100 frames' priority: 180>
	"A hundred frames traced, for the shape of a SECOND and a half rather than of a
	frame: where the scavenge lands, how often Morphic gets a turn, whether the slow
	frame recurs on a period.

	EVICTION BITES HARDEST HERE, and asymmetrically. The outer structure -- the frame,
	the render pass, each Morphic cycle, the probes, which are never evicted at all --
	survives all hundred frames. A PER-INSTANCE method does not: SRFastCube>>renderOn:
	runs once per cube, so a thousand cubes exhaust the 1000-call budget inside frame
	one and it is absent from the remaining ninety-nine. The methods that vanish are
	not the uninteresting tail, they are whatever there are many of.

	So read this for the shape of the window and '1 frame' for what a frame contains.
	The subtitle names the evicted methods, most-called first -- check it before
	concluding something did not run.

	Do not read the timing columns off this one. #timeMap and #selfTimeMap become
	lower bounds for every evicted method, and at this length that is most of them --
	see SWACoverage>>instrumentTrace. Use the profile entries for numbers."
	^ self traceXRFrames: 100
]

{
	#category : #'xr menu',
	#'squeak_changestamp' : 'MCPServer 9/17/2026 17:51'
}
SWAPane class >> xrMenuTraceOneFrame: aMenu [
	<xrMenu: #(world profile trace) label: '1 frame' priority: 160>
	"Trace a single frame and open a flame chart on it: every call that frame made, in
	the order it made them, on a real time axis.

	ONE frame is the honest default for a trace. The profile entries above answer 'what
	is slow' and average over frames to do it; this answers 'what happened', and the
	moment you record more than one frame the picture is a repetition you have to scroll
	past. Reach for it when a frame is intermittently slow and the averages look fine.

	Like the profile entries, the menu action runs in the world process, so the work is
	deferred to the next frame boundary -- the frame this click is part of is NOT the one
	traced. The pragma is only ever scanned by SRMenuRegistry, so this method is inert in
	an image without SqueakXR."
	^ self traceXRFrames: 1
]

{
	#category : #'xr menu',
	#'squeak_changestamp' : 'MCPServer 9/21/2026 11:44'
}
SWAPane class >> xrMenuTraceTenFrames: aMenu [
	<xrMenu: #(world profile trace) label: '10 frames' priority: 170>
	"Ten frames traced. The reason to want this over one frame is precisely that a trace
	does not average: ten frames side by side make a PER-FRAME pattern visible -- the
	step that only runs every third frame, the upload that happens once and then never,
	the frame that took four times as long as its neighbours -- none of which a
	single-frame trace or a ten-frame profile can show.

	The price is EVICTION, not truncation: the log is unbounded, but each method drops
	out after 1000 calls (SWACoverage>>instrumentTrace). Over ten frames the hot inner
	methods will hit that, so the later frames are drawn with those levels missing --
	their callees reattach one level up rather than disappearing. The window subtitle
	says how many methods it happened to. That is the right trade for a trace: it
	spends the budget on the repetitive tail of hot methods instead of on the end of
	the run.

	Ten frames is the middle of three lengths, not a maximum: '1 frame' for the full
	depth of one, '100 frames' for the shape of a second and a half with the inner
	levels evicted away. There is still no 1000-frame trace -- a profile can average
	over a thousand frames and say something true, a trace cannot average."
	^ self traceXRFrames: 10
]

{
	#category : #tally,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> abandonInvocationTally [
	"Tear down a live invocation tally WITHOUT collecting or touching the treemap/UI.
	Safe to call during window teardown (#delete) or from error recovery. Uninstalls
	the wrappers, closes the STOP window, then sweeps ALL strays (layer-aware) as a
	belt-and-braces guarantee that no instrumentation lingers to corrupt unrelated
	tools (the Git-tool DNU). Idempotent."
	self releaseLiveRun.
	liveTally ifNotNil: [
		[liveTally uninstall] on: Error do: [:e | "swept below regardless"].
		liveTally := nil].
	self closeTallyStopWindow.
	SWATallyWrapper resetCallTree.
	SWATimingWrapper resetFrames.
	SWATraceWrapper resetTrace.
	SWAMethodWrapper uninstallAllStrayWrappers
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/21/2026 18:19'
}
SWAPane >> acceptComment: aText [
	"Save the edited comment onto the mark currently being edited. No-op if no row is
	being edited. The mark set notifies all panes so every open Marks editor/list
	refreshes; comments persist in the global SWAMarkSet (image-resident)."
	commentEditKey ifNil: [^ self].
	(self markSetForKey: commentEditKey) ifNil: [^ self].
	(self markSetForKey: commentEditKey) commentAt: commentEditKey put: aText asString.
	commentField ifNotNil: [commentField hasUnacceptedEdits: false]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 6/30/2026 18:24'
}
SWAPane >> acquireTestCoverageThenColor [
	"Run test coverage WITH provenance for the shown packages (forked, Stop-able),
	then color the map by it. Invoked lazily when the user picks 'By test coverage'
	in the Color menu with no coverage data loaded yet -- the menu-driven equivalent
	of the old Cover button. On a broad selection like '*' this never wedges the
	image: hit STOP to abort and keep the partial result."
	| root names tm testClasses |
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Coverage: only on a Code Map'].
	names := root packageNames.
	testClasses := SWACoverage testClassesForPackages: names.
	testClasses isEmpty ifTrue: [
		^ self treemapCoverageStatus: 'Coverage: no related test classes found'].
	tm := self treemap.
	self treemapCoverageStatus: 'Coverage: running ', testClasses size printString,
		' test classes (use STOP to abort)...'.
	SWACoverage
		runProvenanceForPackages: names
		tests: testClasses
		then: [:data |
			tm showCoverageData: data weightMode: #tests.
			tm noteColorMode: #coverage.
			tm coverageStatus: 'Coverage: ', data coveredMethodCount printString,
				' methods, ', data testNames size printString, ' tests (select a method to see them)'.
			self refresh]
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:44'
}
SWAPane >> activeButtonColor [
	^ Color h: 210 s: 0.6 v: 0.7
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:22'
}
SWAPane >> activeStructureKey [
	"The structure symbol currently displayed (#intrinsic by default)."
	^ activeStructureKey ifNil: [activeStructureKey := #intrinsic]
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/28/2026 16:58'
}
SWAPane >> addCallTallyDataset: aSWACoverage name: aName [
	"Turn a collected live tally (a SWACoverage whose resultMap is 'Class>>selector'
	-> invocation count) into a retained, named SWADataset carrying invocation data,
	make it active, and select its #call metric so the map colors by call count.
	The shared tail of BOTH Call-Tally generators (Stop-window and doit); peer of
	#addCoverageDataset:name:. The dataset itself -- including the flamegraph and
	grouping structures -- is built by SWADataset class>>callTallyFrom:named:, so a
	workspace can make the very same dataset without a pane."
	| tm ds callMetric |
	tm := self treemap.
	ds := tm addDataset: (SWADataset callTallyFrom: aSWACoverage named: aName).
	tm selectDataset: ds.
	"Prefer the #call metric (invocation counts) over the default #coverage metric."
	callMetric := ds metrics detect: [:m | m id == #call] ifNone: [nil].
	callMetric ifNotNil: [tm colorMode: callMetric modeSymbol].
	self treemapCoverageStatus: 'Call Tally (', ds name, '): ',
		ds source invocationMap size printString, ' methods invoked'.
	self refresh.
	^ ds
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 7/29/2026 17:24'
}
SWAPane >> addCallTimingDataset: aSWACoverage name: aName [
	"Turn a collected TIMING run into a retained, named SWADataset, make it active,
	and colour the map by SELF time -- the metric that points at where the run
	actually burned its microseconds. #call and #totalTime ride along on the same
	dataset, so the Color menu flips between 'how often' and 'how long' with no
	re-run.

	Stopwatch twin of #addCallTallyDataset:name:, and its shared tail for both timing
	generators (Stop-window and doit). The dataset itself is built by
	SWADataset class>>callTimingFrom:named:, so a workspace can make the very same
	thing without a pane.

	The status line reports the WALL time of the exercise next to the summed self
	time. They differ, and the gap is the honest part: it is everything that ran
	outside the instrumented scope plus the tracing overhead itself."
	| tm ds selfMetric summedSelf |
	tm := self treemap.
	ds := tm addDataset: (SWADataset callTimingFrom: aSWACoverage named: aName).
	tm selectDataset: ds.
	selfMetric := ds metrics detect: [:m | m id == #selfTime] ifNone: [nil].
	selfMetric ifNil: [selfMetric := ds metrics detect: [:m | m id == #call] ifNone: [nil]].
	selfMetric ifNotNil: [tm colorMode: selfMetric modeSymbol].
	summedSelf := aSWACoverage selfTimeMap inject: 0 into: [:sum :each | sum + each].
	self treemapCoverageStatus: 'Call Timing (', ds name, '): ',
		aSWACoverage resultMap size printString, ' methods, ',
		(SWASamplingTallyNode formatMicros: summedSelf), ' attributed of ',
		(SWASamplingTallyNode formatMicros: aSWACoverage wallMicros), ' wall'.
	self refresh.
	^ ds
]

{
	#category : #tally,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 16:56'
}
SWAPane >> addCallTraceDataset: aSWACoverage name: aName [
	"Turn a collected TRACE run into a retained, named SWADataset and make it active.

	Colouring follows the timing twin (self time), because the treemap is still a
	treemap -- the trace lives in the dataset's #trace STRUCTURE, reached from the
	Tree menu, not in the colouring.

	The status line reports the trace's own summary next to the timing one, TRUNCATION
	INCLUDED. That is the number most likely to invalidate what you are about to
	conclude, so it goes where the conclusions are drawn."
	| ds tm selfMetric |
	tm := self codeMapView.
	ds := tm addDataset: (SWADataset callTraceFrom: aSWACoverage named: aName).
	tm selectDataset: ds.
	selfMetric := ds metrics detect: [:m | m id == #selfTime] ifNone: [nil].
	selfMetric ifNotNil: [tm colorMode: selfMetric modeSymbol].
	self treemapCoverageStatus: 'Call Trace (', ds name, '): ',
		aSWACoverage resultMap size printString, ' methods, ',
		aSWACoverage traceStatus, ' -- open it from Tree > Trace (calls over time)'.
	self refresh.
	^ ds
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> addCodeViewButtonsTo: aRow [
	aRow addMorphBack: (self
		newToggleOn: self get: #codeViewKey set: #switchToCodeView:
		segments: (self codeViewSpecs collect: [:spec | spec first -> spec second])).
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:18'
}
SWAPane >> addCompositionDataset: aCompositionData name: aName [
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset compositionFrom: aCompositionData named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Composition (', ds name, '): ',
		aCompositionData associationCount printString, ' associations'.
	self refresh.
	^ ds
]

{
	#category : #context,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/27/2026 18:54'
}
SWAPane >> addContextButtonsTo: aRow [
	"Context toggles; Re-centre, Marks and Tests only show while a context is drawn."
	| toggle |
	contextButtons := Dictionary new.
	#(#(#toggle 'Context' #toggleContext 'Show the selection with what uses it and what it uses')
	  #(#recentre 'Re-centre' #recentreContext 'Centre the context on the selection')
	  #(#marks 'Marks' #centreContextOnMarks 'Centre the context on everything marked')
	  #(#tests 'Tests' #toggleContextTests 'Whether tests count as neighbours')) do: [:spec | | button |
		button := (self buttonLabelled: spec second action: spec third)
			target: view;
			yourself.
		button setBalloonText: spec fourth.
		contextButtons at: spec first put: button].
	toggle := contextButtons at: #toggle.
	aRow addMorphBack: toggle.
	self updateContextButtons
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 17:39'
}
SWAPane >> addCoverageDataset: aCoverageData name: aName [
	"Retain an already-built SWACoverageData as a named, ACTIVE coverage dataset --
	the shared tail of both the file LOAD path (#loadCoverageJson:name:) and the
	async GENERATE paths (coverage run, call tally). Answers the dataset."
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset coverageFrom: aCoverageData named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Coverage (', ds name, '): ', aCoverageData coveredMethodCount printString,
		' methods, ', aCoverageData testNames size printString, ' tests',
		(aCoverageData hasInvocationData ifTrue: [' (+call counts)'] ifFalse: ['']).
	self refresh.
	^ ds
]

{
	#category : #chrome,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> addDepthToggleTo: aRow [
	"The letters are the labels, the spelled-out depths the balloons."
	| sample |
	depthToggle := self
		newToggleOn: self get: #currentDepth set: #setDepth:
		segments: (self depthOrder collect: [:kind | kind -> ('Depth: ', kind asString capitalized)]).
	sample := self buttonLabelled: 'X' action: nil.
	depthToggle icons: self depthLetters font: sample firstSubmorph font.
	aRow addMorphBack: depthToggle.
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 17:39'
}
SWAPane >> addDuplicationDataset: aDuplicationData name: aName [
	"Retain an already-built SWADuplicationData as a named, ACTIVE duplication
	dataset -- the shared tail of the file LOAD path (#loadDuplicationJson:name:)
	and the async GENERATE path. Answers the dataset."
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset duplicationFrom: aDuplicationData named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Duplication (', ds name, '): ', aDuplicationData matchedMethodCount printString,
		' methods with near-duplicates of ', aDuplicationData methodNames size printString, ' analysed'.
	self refresh.
	^ ds
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> addFollowButtonsTo: aRow [
	| spawn |
	((view respondsTo: #codeViewKey) and: [view codeViewKey notNil]) ifTrue: [
		spawn := self buttonLabelled: 'Spawn' action: #spawnFollower.
		spawn setBalloonText: 'Open a second pane that follows this one'.
		aRow addMorphBack: spawn].
	followButton := nil.
	leaderPane ifNil: [^ self].
	followButton := self buttonLabelled: 'Follow' action: #toggleFollow.
	followButton setBalloonText: 'Follow the selection, zoom and range of the pane this one was spawned from'.
	self updateFollowButton.
	aRow addMorphBack: followButton.
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> addFollower: aPane [
	followers ifNil: [followers := WeakSet new].
	followers add: aPane.
]

{
	#category : #datasets,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 11:07'
}
SWAPane >> addGitChurnDataset: aGitChurnData name: aName [
	"Retain an already-built SWAGitChurnData as a named, ACTIVE dataset -- the
	shared tail of the file LOAD path and the async GENERATE path. Answers it."
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset gitChurnFrom: aGitChurnData named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: ds name, ': ', aGitChurnData summaryString.
	self refresh.
	^ ds
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> addPackageHere [
	"[+] acts on whatever set the list is showing: this map's own packages, or the
	shared working set when the view has none."
	^ self packagesShowWorkingSet
		ifTrue: [self addPackageToWorkingSet]
		ifFalse: [self addPackageToCodeMap]
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane >> addPackageToCodeMap [
	"Pane menu: interactively add a whole package to THIS live map. Offers every package
	not already shown, plus a free-text entry for bulk globs like 'Morphic*'. The map is
	rebuilt in place; the stored working set is untouched until you pick 'Set as default
	working set'."
	| root shown candidates choice glob |
	root := self codeRoot ifNil: [^ self].
	shown := root packageNames asSet.
	candidates := ((PackageInfo allPackages collect: [:p | p packageName])
		reject: [:n | shown includes: n]) asSortedCollection asArray.
	choice := UIManager default
		chooseFrom: (Array with: 'Glob or comma list...'), candidates
		values: (Array with: #glob), candidates
		title: 'Add package to this code map'.
	choice ifNil: [^ self].
	glob := choice == #glob
		ifTrue: [UIManager default request: 'Package glob(s) to add' initialAnswer: '']
		ifFalse: [choice].
	(glob isNil or: [glob withBlanksTrimmed isEmpty]) ifTrue: [^ self].
	root addPackages: glob.
	self renameCodeRootToItsPackages.
	self rebuildCodeMap
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> addPackageToWorkingSet [
	"[+] on a pane with no package set of its own: widen the SHARED working set.
	Offers every package not already in it, plus free text for globs like 'Morphic*'."
	| shown candidates choice glob |
	shown := self packagesListItems asSet.
	candidates := ((PackageInfo allPackages collect: [:p | p packageName])
		reject: [:n | shown includes: n]) asSortedCollection asArray.
	choice := UIManager default
		chooseFrom: (Array with: 'Glob or comma list...'), candidates
		values: (Array with: #glob), candidates
		title: 'Add package to the working set'.
	choice ifNil: [^ self].
	glob := choice == #glob
		ifTrue: [UIManager default request: 'Package glob(s) to add' initialAnswer: '']
		ifFalse: [choice].
	(glob isNil or: [glob withBlanksTrimmed isEmpty]) ifTrue: [^ self].
	SWAPane codeMapWorkingSet:
		(self packagesListItems asOrderedCollection add: glob withBlanksTrimmed; yourself).
	self updatePackagesList
]

{
	#category : #context,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> addRangeViewToggleTo: aRow [
	rangeViewToggle := (self
		newToggleOn: view get: #rangeView set: #rangeView:
		segments: {
			#full -> 'Full picture'.
			#context -> 'Context: the changes and what reaches them or they reach'.
			#changes -> 'Changes only'.
			#live -> 'Live image'})
		enabledSelector: #canShowRangeView:;
		icons: self rangeViewIcons font: ((TextStyle named: #DejaVuSansMono) fontOfPointSize: 14);
		yourself.
	aRow addMorphBack: rangeViewToggle.
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:32'
}
SWAPane >> addSampleTallyDataset: aSampleTallyData name: aName [
	"Retain an already-built SWASampleTallyData as a named, ACTIVE #sampleTally
	dataset and color the map by its self-sample heat. Shared tail of the Sample-Tally
	generator; peer of #addCoverageDataset:name: / #addDuplicationDataset:name:."
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset sampleTallyFrom: aSampleTallyData named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Sample Tally (', ds name, '): ',
		aSampleTallyData methodNames size printString, ' methods sampled, ',
		aSampleTallyData totalSamples printString, ' self-samples'.
	self refresh.
	^ ds
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:49'
}
SWAPane >> addTopicDataset: aSWATopicData name: aName [
	"Retain an already-built SWATopicData as a named, ACTIVE #topic dataset and color
	the map by dominant-topic hue family. Shared tail of the Topic generator and the
	Topic file-load path; peer of #addCoverageDataset:name: etc."
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset topicFrom: aSWATopicData named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Topics (', ds name, '): ', aSWATopicData k printString,
		' topics in ', aSWATopicData hueFamilyCount printString, ' hue families, ',
		aSWATopicData methodNames size printString, ' methods'.
	self refresh.
	^ ds
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:39'
}
SWAPane >> addedMorph: aMorph [
	"Hook: a submorph joined me. Since every pop-up and dialog of this tool is now a
	CHILD of the pane rather than a world morph (see #dialogHost), this is exactly
	the moment the XR panel showing us has to re-measure and repaint.

	Filtered to pop-ups on purpose: the pane adds chrome rows, list items and source
	panes all the time, and #refreshMorphPanel walks the XR scene graph."
	super addedMorph: aMorph.
	((aMorph isKindOf: MenuMorph) or: [aMorph isKindOf: DialogWindow])
		ifTrue: [self refreshMorphPanel]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 15:54'
}
SWAPane >> alternateStructureKeyFor: aStructure [
	"Tree-menu key for an alternate VIEW of the base tree. Namespaced so it can
	never collide with #intrinsic or with a dataset's 'modeSymbol/structureKey'."
	^ ('alt/', aStructure key asString) asSymbol
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 15:54'
}
SWAPane >> alternateViewForKey: aKey [
	"Build (once) an alternate VIEW of the base tree -- timeline, calendar -- and
	cache it like any other structure view, so switching back and forth keeps its
	zoom and selection.

	The new view ADOPTS the base view's datasets, so a coverage/churn overlay you
	loaded on the treemap keeps colouring after you morph: the datasets belong to
	the analysis, not to one drawing of it."
	| base built |
	base := self codeMapView ifNil: [^ nil].
	^ self structureViews at: aKey ifAbsentPut: [
		built := nil.
		base alternateStructures do: [:st |
			(self alternateStructureKeyFor: st) == aKey
				ifTrue: [built := st buildViewExtent: view extent]].
		built ifNil: [^ nil].
		built adoptDatasetsFrom: base.
		self wireOverlayFor: built.
		built]
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane >> breadcrumbContents [
	"Breadcrumb string from the view (empty if unsupported)."
	^ (view respondsTo: #breadcrumbString)
		ifTrue: [view breadcrumbString ifNil: ['']]
		ifFalse: ['']
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:51'
}
SWAPane >> browseSelected [
	"Browse button: delegate to the view (it knows what 'selected' means)."
	(view respondsTo: #browseSelected)
		ifTrue: [view browseSelected]
		ifFalse: [Beeper beep]
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:29'
}
SWAPane >> buildBodyRow [
	"Build the body row into bodyRow: laid out left-to-right so the Marks flap can dock
	on the LEFT while the view fills the rest on the right. By default EVERY flap is
	COLLAPSED, shown as a floating tab over a view edge: a vertical 'Marks' tab on the
	LEFT (#showMarksTab -> #openMarks), a horizontal 'Source' tab on the BOTTOM
	(#showSourceTab -> #openSource) and a horizontal 'Data' tab on the TOP
	(#showDataTab -> #openData, only where the view answers #dataPanelFor:).
	Answers bodyRow."
	bodyRow := self newChromeRow
		cellPositioning: #topLeft;
		vResizing: #spaceFill;
		yourself.
	view hResizing: #spaceFill; vResizing: #spaceFill.
	bodyRow addMorphBack: view.
	self showMarksTab.
	self showSourceTab.
	self showDataTab.
	^ bodyRow
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 16:54'
}
SWAPane >> buildCrumbRow [
	"Build the breadcrumb line: the (width-filling) breadcrumb label plus the
	fullscreen toggle pinned at its right. Sets breadcrumbMorph and fullButton.
	Answers the row (this row does NOT wrap, so the right-pinned fullButton stays
	put)."
	| crumbRow |
	breadcrumbMorph := self
		newInfoLine: self breadcrumbContents
		font: (TextStyle default fontOfPointSize: 12)
		color: Color white.
	crumbRow := self newChromeRow.
	crumbRow addMorphBack: breadcrumbMorph.
	self showsFullScreenButton ifTrue: [
		fullButton := self iconButtonGraphic: MenuIcons smallFullscreenOnIcon action: #toggleFullScreen.
		crumbRow addMorphBack: fullButton].
	^ crumbRow
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> buildHeaderRow [
	"Build the wrapping button bar into headerRow: a generic pane HAMBURGER menu
	(far left; overflow home for growing actions like Export/Load), then Back/Browse/
	optional Deselect, then the overlay-gated Data/Tree/Size/Color/Links, then
	the Depth buttons and the name-search field. (Marks and Source are NO LONGER header
	buttons -- each is a floating flap tab over the body: Marks vertical on the LEFT,
	Source horizontal on the BOTTOM; see #buildBodyRow.) Each optional control is
	gated on the view/overlay actually SUPPORTING it, so a view opts into just the
	subset it implements. Answers headerRow.

	Call Tally is no longer a header button: it is a Data-menu generator that pops up
	a STOP window (see #generateCallTallyDataset / #openTallyStopWindow)."
	| menuButton ovl |
	contextButtons := nil.
	rangeViewToggle := nil.
	headerRow := self newChromeRow
		wrapDirection: #topToBottom;
		vResizing: #shrinkWrap;
		yourself.
	"Generic pane menu leads the bar (far left)."
	menuButton := self iconButtonGraphic: MenuIcons smallJustifiedIcon action: #openPaneMenu.
	menuButton setBalloonText: 'Pane menu'.
	headerRow addMorphBack: menuButton.
	headerRow
		addMorphBack: (self buttonLabelled: 'Back' action: #zoomOut);
		addMorphBack: (self buttonLabelled: 'Browse' action: #browseSelected).
	self addFollowButtonsTo: headerRow.
	"Deselect: clear the selection so the map shows everything again."
	(view respondsTo: #selectTileNode:) ifTrue: [
		headerRow addMorphBack: (self buttonLabelled: 'Deselect' action: #deselect)].
	"Data / Tree / Size / Color / Links -- each gated on the overlay SUPPORTING it."
	ovl := self treemapOverlay.
	"TREE is deliberately OUTSIDE the overlay gate. Size/Color/Links are drawn from
	the overlay's option lists so they genuinely need one, but structure switching is
	a property of the PANEL. Gating it on the overlay made the button vanish on
	exactly the views reached by it -- the timeline and calendar have no overlay, so
	once you morphed into one there was no way back."
	((view respondsTo: #codeViewKey) and: [view codeViewKey notNil])
		ifTrue: [self addCodeViewButtonsTo: headerRow].
	self showsTreeButton ifTrue: [
		headerRow addMorphBack: (self buttonLabelled: 'Tree' action: #popUpTreeMenu)].
	ovl ifNotNil: [
		(view respondsTo: #selectDataset:) ifTrue: [
			headerRow addMorphBack: (self buttonLabelled: 'Data' action: #popUpDataMenu)].
		((ovl respondsTo: #sizeModeOptions) and: [ovl sizeModeOptions notEmpty]) ifTrue: [
			headerRow addMorphBack: (self buttonLabelled: 'Size' action: #popUpSizeMenu)].
		"#hasColorModeOptions lets a view say so without computing the options, which
		can mean analysing every shown class (SWAClassDiagram>>colorModeOptions)."
		((ovl respondsTo: #hasColorModeOptions)
			ifTrue: [ovl hasColorModeOptions]
			ifFalse: [(ovl respondsTo: #colorModeOptions) and: [ovl colorModeOptions notEmpty]]) ifTrue: [
			headerRow addMorphBack: (self buttonLabelled: 'Color' action: #popUpColorMenu)].
		(view respondsTo: #decorationMetric) ifTrue: [
			headerRow addMorphBack: (self buttonLabelled: 'Links' action: #popUpDecorationMenu)]].
	"Depth: one segment per level the view offers."
	(view respondsTo: #leafKind:) ifTrue: [self addDepthToggleTo: headerRow].
	((view respondsTo: #hasRangeViews) and: [view hasRangeViews])
		ifTrue: [self addRangeViewToggleTo: headerRow].
	((view respondsTo: #supportsContext) and: [view supportsContext])
		ifTrue: [self addContextButtonsTo: headerRow].
	"Live name-search: dims tiles whose entity name doesn't match what you type."
	(view respondsTo: #searchFor:) ifTrue: [
		headerRow addMorphBack: self newSearchField].
	^ headerRow
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 10:54'
}
SWAPane >> buildInfoLines [
	"Create the three stacked info StringMorphs -- the selection PATH line (big), the
	generic RUN-info line, and the SELECTION-info line -- setting selectionPathMorph,
	runInfoMorph and metaInfoMorph. They are added to the panel by the caller."
	| detailFont metaFont |
	detailFont := (TextStyle default fontOfPointSize: 15) emphasized: 1.
	metaFont := TextStyle default fontOfPointSize: 11.
	selectionPathMorph := self
		newInfoLine: self selectionPathContents
		font: detailFont
		color: (Color gray: 0.95).
	runInfoMorph := self
		newInfoLine: self runInfoContents
		font: metaFont
		color: (Color gray: 0.6).
	metaInfoMorph := self
		newInfoLine: self selectionInfoContents
		font: metaFont
		color: (Color gray: 0.8)
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:10'
}
SWAPane >> buildMaskFrom: aBaseDataset overlay: anOverlayDataset [
	"Create the synthetic MASK dataset 'B \ A' (methods touched in overlay B but not
	in baseline A), retain it, make it the active data source, and refresh. The Code
	Map analog of the Space Tally's 'Diff from this' -- as a SET MASK over method keys.
	An empty mask (B subset of A) is still created (a valid 'nothing new' answer)."
	| tm ds name |
	tm := self treemap.
	name := 'mask(', (anOverlayDataset name ifNil: ['?']), ' \ ',
		(aBaseDataset name ifNil: ['?']), ')'.
	ds := tm addDataset: (SWADataset maskFrom: aBaseDataset minus: anOverlayDataset named: name).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Mask ', ds source expressionString, ': ',
		ds source survivorCount printString, ' methods in ',
		(anOverlayDataset name ifNil: ['B']), ' not in ',
		(aBaseDataset name ifNil: ['A']).
	self refresh.
	^ ds
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWAPane >> buttonLabelled: aString action: aSelector [
	"A header button that sends aSelector to THIS panel when pressed."
	^ self padButton: (SimpleButtonMorph new
		label: aString;
		color: (Color gray: 0.3);
		target: self;
		actionSelector: aSelector;
		hResizing: #rigid; vResizing: #rigid;
		yourself)
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWAPane >> buttonPadding [
	^ 10 @ 6
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 16:56'
}
SWAPane >> canRecordTrace [
	^ self codeMapView notNil and: [self codeMapView rootNode isKindOf: SWACodeRootNode]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> chooseJsonFilePrompt: aPromptString [
	"Open a *.json file chooser and answer the chosen full path, or nil if cancelled.
	Falls back to a text path prompt if no file chooser is available (e.g. headless).
	aPromptString labels the fallback text prompt.

	Uses UIManager's chooser (a FileChooserDialog) rather than StandardFileMenu: the
	latter is a PopUpMenu, i.e. not even a Morph, and so is invisible in XR -- while
	a DialogWindow at least renders. Same chooser #loadMarks already uses."
	| result |
	(UIManager default respondsTo: #chooseFileMatching:label:) ifTrue: [
		result := UIManager default chooseFileMatching: '*.json' label: aPromptString.
		^ (result isNil or: [result isEmpty]) ifTrue: [nil] ifFalse: [result]].
	"Fallback."
	^ (self request: aPromptString initialAnswer: '')
		ifNil: [nil] ifNotNil: [:s | s isEmpty ifTrue: [nil] ifFalse: [s withBlanksTrimmed]]
]

{
	#category : #'marks - persistence',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> chooseMarksFileLabelled: aString [

	| name |
	name := UIManager default
		chooseFileFrom: self class marksDirectory
		matching: '*.json'
		label: aString.
	(name isNil or: [name isEmpty]) ifTrue: [^ nil].
	self class noteMarksFile: name.
	^ name
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> chooseMaskOverlayFor: aBaseDataset [
	"Second step of building a mask: the base A is chosen, now pop up the OVERLAY (B)
	picker -- every maskable dataset except A itself. Picking one builds 'B \ A'."
	| menu overlays |
	overlays := self maskableDatasets reject: [:ds | ds == aBaseDataset].
	overlays isEmpty ifTrue: [
		^ self treemapCoverageStatus: 'Mask: need a second (different) dataset to use as overlay B'].
	menu := MenuMorph new defaultTarget: self.
	menu addTitle: 'Overlay B (kept):  B \ ', (aBaseDataset name ifNil: ['?']).
	overlays do: [:ds |
		menu add: (ds name ifNil: ['?'])
			target: self
			selector: #buildMaskFrom:overlay:
			argumentList: { aBaseDataset. ds }].
	self popUpMenu: menu
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:25'
}
SWAPane >> chromeMorphs [
	^ {headerRow. breadcrumbMorph owner. selectionPathMorph. runInfoMorph. metaInfoMorph}
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> claimLiveRun [
	LiveRunPane := self.
	self class refreshDataPanels.
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 7/20/2026 12:56'
}
SWAPane >> cleanupAllWrappers [
	"MANUAL SAFETY: forcibly remove EVERY instrumentation wrapper still installed in
	the image (layer-aware -- peels stacked wrappers to the real method), drop any live
	tally state, close the STOP window, and report how many were swept. For recovering
	after a crash/snapshot or an abandoned run left wrappers behind (which crash the
	image on the next tally)."
	| n |
	liveTally := nil.
	tallyAsDataset := false.
	self closeTallyStopWindow.
	n := SWAMethodWrapper uninstallAllStrayWrappers.
	self treemapCoverageStatus: 'Removed ', n printString, ' instrumentation wrapper(s)'.
	self inform: 'Removed ', n printString, ' instrumentation wrapper(s).'
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/16/2026 11:37'
}
SWAPane >> clearAllMarks [
	"Menu 'Clear all': remove EVERY mark globally, regardless of selection."
	marksSelectedKeys := Set new.
	marksPrimaryIndex := 0.
	commentEditKey := nil.
	SWAMarkSet default clear
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 17:23'
}
SWAPane >> clearCoverage [
	"Remove the coverage overlay and its status line. Also drops the coverage data
	from the root node (so the #invocations/#tests SIZE metrics disappear) and, if
	the map was sized by one of those dynamic metrics, reverts the size to LOC so it
	does not collapse to an empty map."
	| tm |
	tm := self treemap.
	tm ifNil: [^ self].
	tm showCoverage: nil.
	((tm respondsTo: #rootNode) and: [tm rootNode respondsTo: #coverageData:])
		ifTrue: [tm rootNode coverageData: nil].
	((tm respondsTo: #weightMetric) and: [
		tm weightMetric == #invocations or: [tm weightMetric == #tests]])
		ifTrue: [tm weightMetric: #loc].
	(tm respondsTo: #coverageStatus:) ifTrue: [tm coverageStatus: nil].
	self refresh
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/21/2026 18:26'
}
SWAPane >> clearMarks [
	"Clear button: remove the SELECTED marks if any rows are selected, otherwise ALL
	marks (globally). Every open pane's list + green borders refresh."
	(marksSelectedKeys notNil and: [marksSelectedKeys notEmpty])
		ifTrue: [
			SWAMarkSet default removeAll: marksSelectedKeys asArray.
			SWAMarkSet reviewed removeAll: marksSelectedKeys asArray.
			marksSelectedKeys := Set new.
			marksPrimaryIndex := 0.
			commentEditKey := nil]
		ifFalse: [SWAMarkSet default clear]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:35'
}
SWAPane >> clearReviewed [
	"Drop every review sign-off, after confirming -- there is no undo and the set is
	the record of work already done."
	SWAMarkSet reviewed isEmpty ifTrue: [^ self flashMarksMessage: 'No reviewed marks'].
	(UIManager default confirm: 'Clear all ', SWAMarkSet reviewed size printString,
		' reviewed mark(s)?') ifFalse: [^ self].
	SWAMarkSet reviewed clear.
	marksSelectedKeys := Set new.
	marksPrimaryIndex := 0.
	reviewedPrimaryIndex := 0.
	commentEditKey := nil.
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> clearSelectionShownInLeader [
	keyShownInLeader ifNil: [^ self].
	keyShownInLeader := nil.
	leaderPane view showForeignSelectionKey: nil.
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> clickRow: anIndex in: items shifted: shifted controlled: controlled from: previousIndex [
	"Answers the new primary row. A plain click replaces the selection and reveals the
	mark in an open view; Ctrl toggles; Shift extends from the previous primary row."

	| key |
	marksSelectedKeys ifNil: [marksSelectedKeys := Set new].
	(anIndex between: 1 and: items size) ifFalse: [
		commentEditKey := nil.
		self updateCommentField.
		^ 0].
	key := items at: anIndex.
	shifted
		ifTrue: [self extendSelectionTo: anIndex in: items from: previousIndex]
		ifFalse: [controlled
			ifTrue: [(marksSelectedKeys includes: key)
				ifTrue: [marksSelectedKeys remove: key]
				ifFalse: [marksSelectedKeys add: key]]
			ifFalse: [marksSelectedKeys := Set with: key]].
	commentEditKey := key.
	self updateCommentField.
	(shifted or: [controlled]) ifFalse: [self revealMarkInOpenView: key].
	^ anIndex
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 7/20/2026 13:17'
}
SWAPane >> closeTallyStopWindow [
	"Close and forget the call-tally STOP window, if open. Clears onClose first so a
	deliberate close after collecting does not re-fire the abandon path. Idempotent."
	tallyStopPanel ifNotNil: [
		tallyStopPanel onClose: nil.
		tallyStopPanel closeWindow.
		tallyStopPanel := nil]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 15:59'
}
SWAPane >> codeChangedBy: aView [
	"The views kept for switching share the tree aView just changed."
	self structureViews do: [:each | each == aView ifFalse: [each codeChanged]].
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:18'
}
SWAPane >> codeMapGeneratorEntries [
	"{ menuLabel. generatorSelector } pairs for the async, on-the-fly dataset
	GENERATORS offered -- in italic -- under the Data menu. Each is the async twin of
	the 'Load' button: picking it computes data for the shown packages and retains it
	as a named SWADataset (so it then appears in the Color/Size menus like any loaded
	file). Empty unless the wrapped view is a Code Map.

	Call Tally is TWO-PHASE (instrument -> exercise -> collect): picking it instruments
	and pops up a STOP window; pressing STOP there collects. The label reflects whether
	a tally is currently live. Its ONE-SHOT twin '(instrument + doit)' asks for an
	expression instead and collects the moment that expression returns.

	Call TIMING is the same pair again with a stopwatch: instead of only counting the
	calls it brackets each one with Time utcMicrosecondClock and reports self / total
	microseconds per method, plus the wall time of the whole exercise. It costs much
	more (no eviction, work on every call), so it is offered as a separate mode rather
	than always on -- reach for the tally to find WHAT runs, for the timing to find
	what is SLOW. Only ONE run of either kind can be live, so while one is live the
	menu collapses to a single COLLECT entry for it."
	| entries |
	(self treemap isKindOf: SWACodeTreemapMorph) ifFalse: [^ #()].
	entries := OrderedCollection new.
	entries add: { 'Generate: duplication (clone heat)'. #generateDuplicationDataset }.
	entries add: { 'Generate: composition (ivar types, static)'. #generateCompositionDataset }.
	entries add: { 'Generate: test coverage (run related tests)'. #generateCoverageDataset }.
	liveTally isNil
		ifTrue: [
			entries add: { 'Generate: call tally (instrument + exercise, then Stop)'. #generateCallTallyDataset }.
			entries add: { 'Generate: call tally (instrument + doit)'. #generateCallTallyDoitDataset }.
			entries add: { 'Generate: call TIMING (instrument + exercise, then Stop)'. #generateCallTimingDataset }.
			entries add: { 'Generate: call TIMING (instrument + doit)'. #generateCallTimingDoitDataset }.
			entries add: { 'Generate: call TRACE (instrument + exercise, then Stop)'. #generateCallTraceDataset }]
		ifFalse: [
			"One live run at a time, of any kind; the label says which is waiting.
			Ask #isTraceRun first -- a trace also answers #isTimingRun."
			entries add: { liveTally isTraceRun
				ifTrue: ['Generate: call TRACE -- COLLECT now']
				ifFalse: [liveTally isTimingRun
					ifTrue: ['Generate: call TIMING -- COLLECT now']
					ifFalse: ['Generate: call tally -- COLLECT now']]. #generateCallTallyDataset }].
	entries add: { 'Generate: sample tally (', self class sampleTallyDuration printString, 's CPU heat)'. #generateSampleTallyDataset }.
	entries add: { 'Generate: topic model (k=', self class topicK printString, ')'. #generateTopicDataset }.
	SWAGitHistory workingCopies isEmpty ifFalse: [
		entries add: { 'Generate: git churn (scan a repository''s commits)'. #generateGitChurnDataset }].
	^ entries
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:22'
}
SWAPane >> codeMapView [
	"The intrinsic Code Map view (holds the loaded datasets). It is the view first
	wrapped by this panel; registered under #intrinsic on first structure access."
	^ self structureViews at: #intrinsic ifAbsent: [
		"Not yet registered: the current view IS the intrinsic one (nothing morphed)."
		(view respondsTo: #datasets) ifTrue: [view] ifFalse: [nil]]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 6/24/2026 14:38'
}
SWAPane >> codeRoot [
	"The SWACodeRootNode this panel's code map is showing, or nil if the wrapped
	view is not a code map."
	| tm |
	tm := self treemap.
	(tm notNil and: [tm rootNode isKindOf: SWACodeRootNode])
		ifTrue: [^ tm rootNode].
	^ nil
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> codeViewKey [
	^ (view respondsTo: #codeViewKey) ifTrue: [view codeViewKey]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 14:27'
}
SWAPane >> codeViewSpecs [
	"{ key. label. view class name } for each view of code the pane switches between in place."
	^ #(#(#codeMap 'Code map' #SWACodeTreemapMorph) #(#classDiagram 'Class diagram' #SWAClassDiagram) #(#browser 'Browser' #SWACodeBrowser) #(#linear 'Linear' #SWACodeLinearView) #(#xrCode 'XR Code' #SWAXRCodeView))
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 16:55'
}
SWAPane >> collapseData [
	"Collapse the Data flap: remove the row + splitter (and its floating collapse tab)
	and restore the top 'Data' tab. No-op if not open."
	(dataRow isNil or: [dataRow owner isNil]) ifTrue: [^ self].
	flapHost ifNotNil: [:host | host hideFlap: #data].
	dataSplitter ifNotNil: [dataSplitter delete. dataSplitter := nil].
	dataRow delete. dataRow := nil.
	dataCollapseTab ifNotNil: [dataCollapseTab delete. dataCollapseTab := nil].
	self showDataTab.
	self layoutChanged
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> collapseMarks [
	"Collapse the Marks flap: remove the panel + splitter (and its floating collapse
	tab) and restore the vertical tab over the view's left edge. Called by the panel's
	tab. No-op if not open."
	(self isFlap: #marks showing: marksPanel) ifFalse: [^ self].
	flapHost ifNotNil: [:host | host hideFlap: #marks].
	marksSplitter ifNotNil: [marksSplitter delete. marksSplitter := nil].
	marksPanel delete. marksPanel := nil. marksList := nil. commentField := nil.
	reviewedList := marksTitleMorph := reviewedTitleMorph := nil.
	marksCollapseTab := nil.
	self showMarksTab.
	self layoutChanged
]

{
	#category : #'source - flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> collapseSource [
	"Collapse the Source flap: remove the row + splitter (and its floating collapse
	tab) and restore the bottom 'Source' tab. No-op if not open."
	(self isFlap: #source showing: sourceRow) ifFalse: [^ self].
	flapHost ifNotNil: [:host | host hideFlap: #source].
	sourceSplitter ifNotNil: [sourceSplitter delete].
	sourceRow delete.
	sourceCollapseTab ifNotNil: [sourceCollapseTab delete. sourceCollapseTab := nil].
	self showSourceTab.
	self layoutChanged
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> collectInvocationTally [
	"Read invocation counts from the live tally, uninstall the wrappers, close the STOP
	window, and retain the result as a #call-metric DATASET (the normal Data-menu
	path). A legacy fallback still overlays the green tally ramp directly if a tally
	was somehow started with tallyAsDataset false. Either way the wrappers are
	UNINSTALLED first so instrumentation never lingers.

	The collect+uninstall is wrapped in ensure: with a FULL layer-aware stray-sweep,
	so even if the overlay/UI work fails -- or the tally had layered over an earlier
	leaked run -- NOTHING is left instrumented (the Git-tool DNU came from orphaned
	wrappers).

	THREE kinds of run now arrive here through one ivar, so the dispatch asks
	#isTraceRun BEFORE #isTimingRun: a trace IS a timing run (SWATraceWrapper is a
	SWATimingWrapper and fills the same maps), so testing timing first would harvest
	it correctly but silently throw the event log away.

	That same ensure: also DROPS the shared call-tree capture state
	(SWATallyWrapper resetCallTree). #collectTally has just moved the finished tree
	into the SWACoverage, so nothing is lost -- but CallTreeWatched strongly holds
	every instrumented CompiledMethod (~70k, ~6 MB of bytecode, pinning ~5k classes
	and every method recompiled since), and it used to survive until the NEXT tally.
	Cleanup belongs in the ensure:, not after the early ^, precisely because the
	dataset branch below returns non-locally."
	| n tm cov timing tracing |
	liveTally ifNil: [^ self].
	cov := liveTally.
	self releaseLiveRun.
	"ONE ivar holds either flavour of live run, so ask the run itself which harvest
	it needs: a TIMING run (SWATimingWrapper) must be read with #collectTiming, which
	also freezes the wall clock and the microsecond maps."
	tracing := cov isTraceRun.
	timing := cov isTimingRun.
	[tracing
		ifTrue: [cov collectTrace]
		ifFalse: [timing ifTrue: [cov collectTiming] ifFalse: [cov collectTally]].
	 cov uninstall]
		ensure: [
			SWAMethodWrapper uninstallAllStrayWrappers.
			SWATallyWrapper resetCallTree.
			SWATimingWrapper resetFrames.
			SWATraceWrapper resetTrace].
	self closeTallyStopWindow.
	n := cov resultMap size.
	tm := self treemap.
	tallyAsDataset == true
		ifTrue: [
			tallyAsDataset := false.
			liveTally := nil.
			tracing ifTrue: [
				^ self addCallTraceDataset: cov name: self nextCallTraceName].
			^ timing
				ifTrue: [self addCallTimingDataset: cov name: self nextCallTimingName]
				ifFalse: [self addCallTallyDataset: cov name: self nextCallTallyName]].
	tm showCoverage: cov.
	(tm respondsTo: #noteColorMode:) ifTrue: [tm noteColorMode: #tally].
	self treemapCoverageStatus: 'Tally: ', n printString, ' methods invoked'.
	self refresh.
	liveTally := nil
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/21/2026 18:19'
}
SWAPane >> commentFieldText [
	"The comment for the mark currently being edited (primary/last-clicked row), as
	Text for the PluggableTextMorph."
	commentEditKey ifNil: [^ Text new].
	^ ((self markSetForKey: commentEditKey)
		ifNil: [^ Text new]
		ifNotNil: [:set | set commentAt: commentEditKey]) asText
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/16/2026 11:37'
}
SWAPane >> copyMarks [
	"Copy marks to the clipboard: the SELECTED marks if any rows are selected,
	otherwise ALL marks. Each line is 'key' or 'key  --  comment'."
	| picked |
	picked := self selectedMarkKeys.
	SWAMarkSet default copyKeysToClipboard: picked.
	self flashMarksMessage: 'Copied ', picked size printString, ' mark(s)'
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/21/2026 18:26'
}
SWAPane >> copyReviewed [
	"Copy the whole reviewed set to the clipboard, one 'key' or 'key  --  comment' per line."
	SWAMarkSet reviewed copyToClipboard.
	self flashMarksMessage: 'Copied ', SWAMarkSet reviewed size printString, ' reviewed mark(s)'
]

{
	#category : #'as yet unclassified',
	#'squeak_changestamp' : 'MCPServer 7/20/2026 12:58'
}
SWAPane >> coverageTally [
	"BACKWARD COMPAT: the Tally header button was removed in favour of the Data-menu
	'Generate: call tally' + STOP window. Old panels built before that change still
	carry a Tally button wired here; route it to the new flow so it never DNUs
	(#generateCallTallyDataset installs + opens the STOP window, or collects if live)."
	^ self generateCallTallyDataset
]

{
	#category : #'cross-ref',
	#'squeak_changestamp' : 'MCPServer 6/23/2026 15:37'
}
SWAPane >> crossRefMenuLabel [
	"Human-readable label for this panel in a cross-reference chooser:
	the enclosing window's title, else the view's class name."
	| win |
	win := self enclosingWindow.
	(win notNil and: [win label notNil]) ifTrue: [^ win label].
	^ view class name
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:56'
}
SWAPane >> crossReferenceAsDataset: aPeerPanel [
	"Data-menu action for a peer entry: wrap the peer view as a #peer dataset (its
	per-key weight becomes a color metric), retain + select it. This IS the old X-ref
	behavior, now a normal, mix-and-matchable dataset. If this peer is already loaded
	as a dataset, just re-select it rather than duplicating."
	| tm peerView existing ds |
	tm := self treemap.
	peerView := aPeerPanel treemap.
	(tm isNil or: [peerView isNil]) ifTrue: [^ Beeper beep].
	existing := (tm respondsTo: #datasets)
		ifTrue: [tm datasets detect: [:d | d kind == #peer and: [d source peerView == peerView]] ifNone: [nil]]
		ifFalse: [nil].
	ds := existing ifNil: [
		tm addDataset: (SWADataset
			peerFrom: (SWAPeerViewSource new peerView: peerView; yourself)
			named: aPeerPanel crossRefMenuLabel)].
	tm selectDataset: ds.
	self refresh
]

{
	#category : #chrome,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:32'
}
SWAPane >> currentDepth [
	"nil renders the full depth."
	(view respondsTo: #leafKind) ifFalse: [^ nil].
	^ view leafKind ifNil: [self depthOrder last]
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/20/2026 14:06'
}
SWAPane >> dataMenuMorph [
	"Build the top-level Data menu for ANY view: None, one entry per RETAINED dataset,
	then -- on its own line -- the MASK combinator (B \ A over two of those datasets),
	then -- in italic, below a separator -- the async GENERATOR entries (the on-the-fly
	twins of the 'Load' button: compute duplication/coverage/... for the shown
	packages and retain the result as a dataset). Finally -- below a separator -- one
	entry per OPEN PEER view (cross-reference as a dataset). The active dataset is
	ticked. Answers nil if there is nothing to pick."
	| tm menu active current peers any gens |
	tm := self treemap.
	tm ifNil: [^ nil].
	menu := MenuMorph new defaultTarget: self.
	active := (tm respondsTo: #activeDataset) ifTrue: [tm activeDataset] ifFalse: [nil].
	current := active ifNil: [#none] ifNotNil: [active modeSymbol].
	menu add: (current == #none ifTrue: ['* '] ifFalse: ['   ']), 'None (intrinsic)'
		selector: #setDataMode: argument: #none.
	any := false.
	(tm respondsTo: #datasets) ifTrue: [
		tm datasets do: [:ds |
			any := true.
			menu add: (current == ds modeSymbol ifTrue: ['* '] ifFalse: ['   ']),
					'Data: ', (ds name ifNil: ['?'])
				selector: #setDataMode: argument: ds modeSymbol]].
	"MASK combinator: set-subtract two loaded datasets (B \ A). Own line, right after
	the dataset list it operates on. Only when there are >=2 maskable operands."
	self maskableDatasets size >= 2 ifTrue: [
		menu addLine.
		menu add: 'Mask (B \ A): new methods only...' selector: #popUpMaskBaseMenu argument: nil].
	"Italic async GENERATOR entries (compute a dataset on the fly)."
	gens := self codeMapGeneratorEntries.
	gens isEmpty ifFalse: [
		any := true.
		menu addLine.
		gens do: [:pair |
			| item |
			menu add: pair first selector: pair second argument: nil.
			item := menu lastSubmorph.
			(item isKindOf: MenuItemMorph) ifTrue: [item emphasis: 2]]].
	peers := self peerPanels.
	peers isEmpty ifFalse: [
		menu addLine.
		peers do: [:p |
			menu add: 'X-ref: ', p crossRefMenuLabel
				selector: #crossReferenceAsDataset: argument: p]].
	^ (any or: [peers notEmpty]) ifTrue: [menu] ifFalse: [nil]
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/1/2026 10:13'
}
SWAPane >> datasetNameFor: aPath [
	"A short display name for a dataset loaded from aPath: the file's base name."
	| segs |
	aPath ifNil: [^ 'loaded'].
	segs := (aPath asString copyReplaceAll: '\' with: '/') findTokens: '/'.
	^ segs isEmpty ifTrue: [aPath asString] ifFalse: [segs last]
]

{
	#category : #'marks - persistence',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> defaultMarksFileName [
	^ self class marksDirectory fullNameFor: 'swa-marks.json'
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> defaultReviewedFileName [
	"The suggested file name for the reviewed set, in the marks directory. A separate
	sidecar from swa-marks.json: review sign-offs outlive any one working set."
	^ self class marksDirectory fullNameFor: 'swa-reviewed.json'
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> delete [
	"Closing the pane/window MUST tear down any live invocation tally, otherwise the
	installed wrappers are orphaned (their owning liveTally is dropped) and linger in
	every method dictionary -- silently corrupting unrelated tools (seen as the Git
	tool's ByteSymbol>>refTreeRoots DNU). Uninstall first, then proceed with normal
	morph deletion."
	liveTally ifNotNil: [self abandonInvocationTally].
	self treemap ifNotNil: [:each | each unregisterCrossReferenceLinks].
	leaderPane ifNotNil: [:leader | leader removeFollower: self].
	super delete
]

{
	#category : #chrome,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 16:17'
}
SWAPane >> depthLetters [
	"depth kind -> the single capital its quick-jump button shows. Derived, not fixed:
	#class and #category both start with C, so a later depth takes its first letter
	that is still free rather than repeating one already used. The balloon spells the
	depth out, so the letter only has to be unique."
	| used letters |
	used := Set new.
	letters := Dictionary new.
	self depthOrder do: [:kind |
		| letter |
		letter := (kind asString
			detect: [:char | (used includes: char asUppercase) not]
			ifNone: [kind asString first]) asUppercase.
		used add: letter.
		letters at: kind put: (String with: letter)].
	^ letters
]

{
	#category : #chrome,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 16:17'
}
SWAPane >> depthOrder [
	"The depths this view offers, in cycle order. A view may narrow the default to its
	own meaningful ones via #leafKindOrder -- e.g. the class diagram cycles Class <->
	Method rather than the treemap's four."
	^ (view notNil and: [view respondsTo: #leafKindOrder])
		ifTrue: [view leafKindOrder]
		ifFalse: [{ #package. #class. #category. #method }]
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 7/1/2026 14:48'
}
SWAPane >> deselect [
	"Header 'Deselect' button: clear the current selection so the map shows EVERYTHING
	again -- drops the selected tile, any link/coverage selection filters, and any
	duplicate diff. Restores the full overview and forces a repaint of the map + its
	overlay so the tiles/links redraw immediately."
	(view respondsTo: #selectTileNode:)
		ifTrue: [view selectTileNode: nil].
	"Force the tile layer + overlay to repaint (selection border, filtered links, dim)."
	(view respondsTo: #flushCacheKeepingSelection)
		ifTrue: [view flushCacheKeepingSelection].
	view changed.
	(view respondsTo: #overlayMorph)
		ifTrue: [view overlayMorph ifNotNil: [:o | o changed]].
	self refresh
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 14:59'
}
SWAPane >> detailInfoContents [
	"Multi-line details for the Show-mode details box (beside the source). Views opt
	in by implementing #detailInfoString; otherwise '' (no box content)."
	(view respondsTo: #detailInfoString) ifTrue: [^ view detailInfoString ifNil: ['']].
	^ ''
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:46'
}
SWAPane >> dialogHost [
	"The morph pop-up menus and dialogs are parented to. On an XR container the buttons are on a panel of their own, away from the pane, so there they open in the world, which puts a menu on a panel at the clicking hand (SRPasteUpMorph>>panelTransformFor:in:)."
	flapHost ifNil: [^ self].
	^ self world ifNil: [self]
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:25'
}
SWAPane >> dockChrome [
	(headerRow isNil or: [headerRow owner == self]) ifTrue: [^ self].
	self chromeMorphs reverseDo: [:each | self addMorphFront: each].
]

{
	#category : #'as yet unclassified',
	#'squeak_changestamp' : 'MCPServer 6/23/2026 12:07'
}
SWAPane >> enclosingWindow [
	"The SystemWindow that contains this panel, or nil if opened bare in the world."
	^ self ownerThatIsA: SystemWindow
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 17:45'
}
SWAPane >> enforceMinimumWindowWidth [
	"Set the enclosing window's MINIMUM width to the button bar's natural one-row
	width (#headerNaturalWidth), and widen the window to it if it is currently
	narrower. This guarantees the window can't be sized so narrow that buttons clip,
	while still allowing the bar to wrap on extra rows above that floor. The MAP
	follows the window width either way (it is #spaceFill), so the window -- not the
	button bar -- drives the map width."
	| win minW |
	win := self enclosingWindow ifNil: [^ self].
	minW := self headerNaturalWidth.
	win minimumExtent: minW @ (win minimumExtent y max: 320).
	win width < minW ifTrue: [win extent: minW @ win height]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> exportCoverage [
	"Button: write the current provenance coverage (SWACoverageData) to a reusable,
	image-independent JSON file. (Export is a save -- a text prompt with a default
	path is friendlier than a chooser for naming a new file.)"
	| data path |
	data := self treemap coverageData.
	data ifNil: [^ self treemapCoverageStatus: 'No coverage to export (run Cover first)'].
	path := self
		request: 'Write coverage JSON to:'
		initialAnswer: (FileDirectory default fullNameFor: 'swa-coverage.json').
	(path isNil or: [path isEmpty]) ifTrue: [^ self].
	[data writeToFile: path withBlanksTrimmed]
		on: Error do: [:e | ^ self treemapCoverageStatus: 'Export failed: ', e messageText].
	self treemapCoverageStatus: 'Coverage written to ', path withBlanksTrimmed
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> extendSelectionTo: anIndex in: items from: previousIndex [

	| from |
	from := previousIndex = 0 ifTrue: [anIndex] ifFalse: [previousIndex].
	marksSelectedKeys := Set new.
	(from min: anIndex) to: (from max: anIndex) do: [:i |
		(i between: 1 and: items size) ifTrue: [marksSelectedKeys add: (items at: i)]].
]

{
	#category : #'flaps - host',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 16:54'
}
SWAPane >> flapHost [
	^ flapHost
]

{
	#category : #'flaps - host',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> flapHost: anObject [
	"With a host the flaps and the header are not docked into the pane but handed over with #showFlap:morph: and #hideFlap:, e.g. to show each on its own panel in XR."
	flapHost := anObject.
	self hideMarksTab; hideSourceTab; hideDataTab.
	flapHost
		ifNil: [
			self dockChrome.
			self showDataTab]
		ifNotNil: [
			fullButton ifNotNil: [fullButton delete. fullButton := nil].
			self handChromeTo: flapHost].
	self showMarksTab; showSourceTab.
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/27/2026 16:43'
}
SWAPane >> flapState [
	"Which flaps are open, each with the height it was dragged to; nil while it shrink-wraps."
	| state |
	state := Dictionary new.
	(marksPanel notNil and: [marksPanel owner notNil]) ifTrue: [state at: #marks put: nil].
	(sourceRow notNil and: [sourceRow owner notNil]) ifTrue: [state at: #source put: sourceRow height].
	(dataRow notNil and: [dataRow owner notNil]) ifTrue: [
		state at: #data put: (dataRow vResizing == #rigid ifTrue: [dataRow height])].
	^ state
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:32'
}
SWAPane >> flashMarksMessage: aString [
	"Briefly show feedback (e.g. after Copy) in the run-info line."
	self showMessage: aString
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:09'
}
SWAPane >> focusMarkedLabel [

	^ ((view respondsTo: #focusMarked) and: [view focusMarked])
		ifTrue: ['<yes>Focus marked']
		ifFalse: ['<no>Focus marked']
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 14:18'
}
SWAPane >> focusSearchField: evt [
	"Give the header search field keyboard focus (Ctrl+F). Selects any existing text so
	the user can type over it immediately."
	searchField ifNil: [^ self].
	evt hand newKeyboardFocus: searchField.
	searchField selectAll
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:39'
}
SWAPane >> followLeader [
	"Take over what changed at the leader since the last time: its range, else its zoom
	and selection. Only changes count, so a pane that went its own way stays there
	until the leader moves. Following refreshes this pane, which notifies the next pane
	down the chain."
	| leaderView key state |
	(following == true and: [leaderPane notNil and: [leaderPane world notNil]]) ifFalse: [^ self].
	followingNow == true ifTrue: [^ self].
	leaderView := leaderPane view.
	(leaderView respondsTo: #codeViewKey) ifFalse: [^ self].
	leaderView codeViewKey ifNil: [^ self].
	key := leaderView selectedNode ifNotNil: [:node | node crossRefKey].
	state := { leaderView gitChanges. leaderView rangeView. leaderView currentFocus. key }.
	(followedState notNil
		and: [followedState first == state first
		and: [(followedState allButFirst) = (state allButFirst)]]) ifTrue: [^ self].
	followedState := state.
	followingNow := true.
	[view gitChanges == leaderView gitChanges
		ifFalse: [
			view takeOverFrom: leaderView.
			self refreshDataPanel]
		ifTrue: [
			(leaderView hasRangeViews and: [view hasRangeViews and: [view rangeView ~~ leaderView rangeView]])
				ifTrue: [view rangeView: leaderView rangeView].
			view currentFocus = leaderView currentFocus ifFalse: [view focusOn: leaderView currentFocus].
			(view selectedNode ifNotNil: [:node | node crossRefKey]) = key ifFalse: [
				key
					ifNil: [view selectedNode: nil]
					ifNotNil: [view selectNodeForKey: key]]].
		self clearSelectionShownInLeader]
			ensure: [followingNow := false].
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:39'
}
SWAPane >> followPane: aPane [
	leaderPane := aPane.
	following := true.
	followedState := nil.
	aPane addFollower: self.
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/20/2026 12:55'
}
SWAPane >> generateCallTallyDataset [
	"Data-menu GENERATE (async twin of Load): a live CALL TALLY as a dataset. This is
	inherently TWO-PHASE and must be driven carefully -- instrumenting every shown
	method installs self-evicting wrappers that stay live until collected:
	  1st pick -- instrument the shown packages (wrappers installed) AND pop up a small
	              STOP window;
	  2nd phase -- press STOP in that window to collect the counts, UNINSTALL the
	               wrappers, and retain the result as a named SWADataset whose #call
	               metric colours the map.
	Between the two, EXERCISE the system so calls are counted. If a tally is already
	live, this just collects (idempotent with the Stop button)."
	| root |
	liveTally ifNotNil: [^ self collectInvocationTally].
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Call Tally: only on a Code Map'].
	tallyAsDataset := true.
	self startInvocationTally: root.
	self openTallyStopWindow
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> generateCallTallyDoitDataset [
	"Data-menu GENERATE: the ONE-SHOT twin of #generateCallTallyDataset. Instead of
	instrument -> exercise by hand -> press STOP, it asks for an EXPRESSION, then

	  1. instruments every method of the packages this Code Map shows,
	  2. evaluates the expression,
	  3. collects and uninstalls THE MOMENT the expression returns,

	and retains the counts as a named SWADataset coloured by its #call metric --
	the same shape the STOP path produces, so the two are mask-comparable.

	The scope comes from the map, which is the whole point: you see what will be
	instrumented before you run it. The expression is remembered for the next run.

	Errors in the doit are CAUGHT rather than opening a debugger: a debugger sitting
	open on a fully instrumented image is how wrappers get stranded. Whatever the
	doit managed to call before failing is still tallied, and the error goes to the
	status line. Refuses while another tally is live -- collect that one first."
	| root src cov failure |
	liveTally ifNotNil: [
		^ self treemapCoverageStatus: 'Call Tally: a tally is already live -- COLLECT it first'].
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Call Tally: only on a Code Map'].
	src := self
		requestMultiLine: 'Expression to tally (', root packageNames size printString,
			' package(s) instrumented; collected when it returns):'
		initialAnswer: (LastTallyDoit ifNil: ['Smalltalk garbageCollect'])
		answerHeight: 120.
	(src isNil or: [src asString withBlanksTrimmed isEmpty]) ifTrue: [^ self].
	LastTallyDoit := src asString.
	self treemapCoverageStatus: 'Call Tally: instrumenting, then running the doit...'.
	cov := SWACoverage tallyPackages: root packageNames while: [
		[Compiler evaluate: LastTallyDoit for: nil logged: false]
			on: Error, Halt
			do: [:e | failure := e description. e return: nil]].
	self addCallTallyDataset: cov name: self nextCallTallyName.
	failure ifNotNil: [
		self treemapCoverageStatus: 'Call Tally (doit FAILED: ', failure, ') -- partial counts kept']
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 7/29/2026 17:24'
}
SWAPane >> generateCallTimingDataset [
	"Data-menu GENERATE: the STOPWATCH twin of #generateCallTallyDataset. Same
	two-phase shape -- instrument, exercise, press STOP -- but the wrappers bracket
	every call with Time utcMicrosecondClock, so what comes back is not only 'how
	often was this called' but 'how long did it take', split into self and total time
	(the Smalltalk answer to wrapping every JavaScript function in performance.now()).

	  1st pick -- instrument the shown packages with SWATimingWrapper AND pop up the
	              STOP window;
	  2nd phase -- press STOP to collect the times, UNINSTALL the wrappers, and retain
	               the result as a named SWADataset coloured by its #selfTime metric.

	Cost, up front: timing does NOT evict, so unlike the counting tally the overhead
	does not decay as hot methods drop out -- the image stays slow for the whole run.
	Instrument the packages you suspect, not everything, and exercise briefly.

	If a run is already live this just collects it, whichever kind it is (idempotent
	with the Stop button)."
	| root |
	liveTally ifNotNil: [^ self collectInvocationTally].
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Call Timing: only on a Code Map'].
	tallyAsDataset := true.
	self startInvocationTiming: root.
	self openTallyStopWindow
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> generateCallTimingDoitDataset [
	"Data-menu GENERATE: the ONE-SHOT stopwatch. Asks for an EXPRESSION, then

	  1. instruments every method of the packages this Code Map shows with timing
	     wrappers,
	  2. evaluates the expression while the clock runs,
	  3. collects and uninstalls THE MOMENT it returns,

	and retains the measured times as a named SWADataset coloured by #selfTime. This
	is the variant to reach for: a bounded expression keeps the tracing overhead
	bounded too, and the reported wall time then actually means something -- 'this
	doit took N ms, and here is where the microseconds went'.

	Shares LastTallyDoit with the counting twin, so you can time the very expression
	you just tallied without retyping it.

	Errors in the doit are CAUGHT rather than opening a debugger -- a debugger sitting
	open on a fully instrumented image is how wrappers get stranded. Whatever ran
	before the failure is still measured. Refuses while another run is live."
	| root src cov failure |
	liveTally ifNotNil: [
		^ self treemapCoverageStatus: 'Call Timing: a run is already live -- COLLECT it first'].
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Call Timing: only on a Code Map'].
	src := self
		requestMultiLine: 'Expression to TIME (', root packageNames size printString,
			' package(s) instrumented; collected when it returns):'
		initialAnswer: (LastTallyDoit ifNil: ['Smalltalk garbageCollect'])
		answerHeight: 120.
	(src isNil or: [src asString withBlanksTrimmed isEmpty]) ifTrue: [^ self].
	LastTallyDoit := src asString.
	self treemapCoverageStatus: 'Call Timing: instrumenting, then running the doit...'.
	cov := SWACoverage timePackages: root packageNames while: [
		[Compiler evaluate: LastTallyDoit for: nil logged: false]
			on: Error, Halt
			do: [:e | failure := e description. e return: nil]].
	self addCallTimingDataset: cov name: self nextCallTimingName.
	failure ifNotNil: [
		self treemapCoverageStatus: 'Call Timing (doit FAILED: ', failure, ') -- partial times kept']
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 11:23'
}
SWAPane >> generateCallTraceDataset [
	"Data-menu GENERATE: the TRACE mode. Same two-phase shape as the tally and the
	timing -- instrument, exercise, press STOP -- but what comes back is the run
	itself, call by call, on a wall-clock axis, instead of a summary of it.

	  1st pick -- instrument the shown packages with SWATraceWrapper AND pop up the
	              STOP window;
	  2nd phase -- press STOP to collect, UNINSTALL, and retain the result as a named
	               SWADataset carrying the Timeline (trace) structure alongside the
	               ordinary timing flamegraph.

	When to reach for this rather than the timing mode: use TIMING to find which
	method is slow, TRACE to find out WHY a particular moment was slow -- the call
	that ran twice when it should have run once, the gap where nothing instrumented
	was running, the render frame that the UI process preempted. Timing answers with
	a distribution; tracing answers with a story, and only tracing can show two
	processes interleaving.

	Costs the most of the three: no eviction, work on every call, and 32 bytes of
	buffer per call with a hard cap. Keep the scope and the exercise small.

	If a run is already live this just collects it, whichever kind it is (idempotent
	with the Stop button)."
	| root |
	liveTally ifNotNil: [^ self collectInvocationTally].
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Call Trace: only on a Code Map'].
	tallyAsDataset := true.
	self startInvocationTrace: root.
	self openTallyStopWindow
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:18'
}
SWAPane >> generateCompositionDataset [
	"Data-menu GENERATE: read the ivar types of every class on the map -- from the
	image, or from git when a commit range is shown -- in a fork, then retain the
	result as a dataset."
	| tm classes label |
	tm := self treemap.
	tm rootNode ifNil: [^ self].
	classes := OrderedCollection new.
	tm rootNode withAllChildrenDo: [:node |
		(node isKindOf: SWACodeClassNode) ifTrue: [classes add: node theClass]].
	label := 'Composition ', tm rootNode name.
	self treemapCoverageStatus: 'Composition: analysing ', classes size printString, ' classes...'.
	[ | data |
	  data := SWACompositionData fromClasses: classes named: label.
	  WorldState addDeferredUIMessage: [self addCompositionDataset: data name: label] ]
		forkAt: Processor userBackgroundPriority
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 17:39'
}
SWAPane >> generateCoverageDataset [
	"Data-menu GENERATE (async twin of Load): run SUnit coverage WITH provenance for
	the shown packages' related tests (forked + Stop-able via SWACoverage's run
	panel), then retain the result as a named, active SWADataset exactly as loading a
	coverage *.json would. Safe on a broad selection -- hit STOP to keep the partial."
	| root names testClasses |
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Coverage: only on a Code Map'].
	names := root packageNames.
	testClasses := SWACoverage testClassesForPackages: names.
	testClasses isEmpty ifTrue: [
		^ self treemapCoverageStatus: 'Coverage: no related test classes found'].
	self treemapCoverageStatus: 'Coverage: running ', testClasses size printString,
		' test classes (use STOP to abort)...'.
	SWACoverage
		runProvenanceForPackages: names
		tests: testClasses
		then: [:data | self addCoverageDataset: data name: 'Coverage (generated)']
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 17:39'
}
SWAPane >> generateDuplicationDataset [
	"Data-menu GENERATE (async twin of Load): compute a duplication scan of the shown
	packages IN A FORK -- with an interruptible progress bar -- then retain the result
	as a named, active SWADataset exactly as loading a *.json would. Never wedges the
	UI: the fork runs at background priority and the dataset is installed back on the
	UI process."
	| root names |
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Duplication: only on a Code Map'].
	names := root packageNames.
	names isEmpty ifTrue: [^ self treemapCoverageStatus: 'Duplication: no packages shown'].
	self treemapCoverageStatus: 'Duplication: analysing ', names size printString, ' package(s)...'.
	[ | data |
	  data := SWADuplicationData generatePackages: names asArray.
	  WorldState addDeferredUIMessage: [
		self addDuplicationDataset: data name: 'Duplication (generated)'] ]
		forkAt: Processor userBackgroundPriority
]

{
	#category : #datasets,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 11:03'
}
SWAPane >> generateGitChurnDataset [
	"Data-menu GENERATE: scan a GitS repository's recent history and colour THIS map
	by per-method git churn. This is the point where the two halves meet -- the Git
	Map shows the history laid out by time, this shows the same history laid out on
	the code.

	The scan costs a two-tree git diff per commit, so it asks how far back to go and
	runs FORKED at background priority; the dataset is installed back on the UI
	process when it is done."
	| wc n |
	wc := SWAGitHistory chooseWorkingCopy ifNil: [^ self].
	n := UIManager default
		request: 'Scan how many commits back from HEAD?'
		initialAnswer: SWAGitHistory defaultMaxCommits printString.
	(n isNil or: [n isEmpty]) ifTrue: [^ self].
	self treemapCoverageStatus: 'Git churn: scanning ', n, ' commits...'.
	[ | history root data total |
	  history := (SWAGitHistory on: wc) maxCommits: n asInteger; yourself.
	  total := history commitsToScan size.
	  "#buildTreeProgress:, not #buildTree: a Morphic progress bar must not be
	  driven from a forked background process -- we report through the panel's own
	  status line on the UI process instead."
	  root := history buildTreeProgress: [:i :c |
		i \\ 5 = 0 ifTrue: [
			WorldState addDeferredUIMessage: [
				self treemapCoverageStatus: 'Git churn: commit ',
					i printString, ' / ', total printString]]].
	  data := SWAGitChurnData fromGitTree: root.
	  data repositoryName: history rootLabel.
	  WorldState addDeferredUIMessage: [
		self addGitChurnDataset: data
			name: 'Git churn ', (data repositoryName ifNil: ['']), ' (', n, ' commits)'] ]
		forkAt: Processor userBackgroundPriority
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:32'
}
SWAPane >> generateSampleTallyDataset [
	"Data-menu GENERATE (async twin of Load): run the external st-spy SAMPLING
	profiler against THIS image for #sampleTallyDuration seconds (a Preferences-
	configurable class pragma, default 10s), then retain the per-method self-sample
	counts as a named #sampleTally SWADataset that colors the map by CPU self-time
	heat. Fully async: st-spy samples in a detached process and #whenReadyDo: builds
	the tree + installs the dataset back on the UI process. EXERCISE the image during
	the window so there is something to sample."
	| tally secs |
	(self treemap isKindOf: SWACodeTreemapMorph) ifFalse: [
		^ self treemapCoverageStatus: 'Sample Tally: only on a Code Map'].
	secs := self class sampleTallyDuration.
	tally := SWASamplingTally new
		duration: secs;
		showProgress: true;
		yourself.
	tally record.
	tally failed ifTrue: [
		^ self treemapCoverageStatus: 'Sample Tally: could not start -- ', tally failureReason].
	self treemapCoverageStatus: 'Sample Tally: sampling this image for ', secs printString,
		's (exercise it now)...'.
	tally whenReadyDo: [:spy | | data |
		data := SWASampleTallyData fromSamplingTree: spy rootNode.
		self addSampleTallyDataset: data name: 'Sample Tally (', secs printString, 's)']
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:49'
}
SWAPane >> generateTopicDataset [
	"Data-menu GENERATE (async twin of Load): fit a Biterm Topic Model over the shown
	packages' methods IN A FORK (k = #topicK, sweeps = #topicSweeps, both Preferences-
	configurable), then retain the resulting SWATopicData as a named #topic SWADataset
	that tints each method by its dominant topic's hue family. Runs at background
	priority; the dataset is installed back on the UI process."
	| root leaves k sweeps |
	root := self codeRoot.
	root ifNil: [^ self treemapCoverageStatus: 'Topic: only on a Code Map'].
	leaves := OrderedCollection new.
	root withAllChildrenDo: [:n | (n isKindOf: SWACodeMethodNode) ifTrue: [leaves add: n]].
	leaves isEmpty ifTrue: [^ self treemapCoverageStatus: 'Topic: no methods shown'].
	k := self class topicK.
	sweeps := self class topicSweeps.
	self treemapCoverageStatus: 'Topic: fitting BTM (k=', k printString, ', ',
		sweeps printString, ' sweeps) over ', leaves size printString, ' methods...'.
	[ | model data |
	  model := SWABitermTopicModel onMethodNodes: leaves.
	  model k: k.
	  data := model buildAndRun: sweeps.
	  WorldState addDeferredUIMessage: [
		data isNil
			ifTrue: [self treemapCoverageStatus: 'Topic: corpus empty after pruning -- nothing to model']
			ifFalse: [self addTopicDataset: data name: 'Topics (k=', k printString, ')']] ]
		forkAt: Processor userBackgroundPriority
]

{
	#category : #'covering tests pane',
	#'squeak_changestamp' : 'MCPServer 7/1/2026 14:37'
}
SWAPane >> growCoveringTestsPaneBy: deltaPixels [
	"Widen (positive) or narrow (negative) the covering-tests / duplicates list column
	by deltaPixels, from the SWAListSplitter drag. Clamped to a sane range; the source
	pane (spaceFill) absorbs the change. Relays out the Show row."
	coveringTestsColumn ifNil: [^ self].
	coveringTestsWidth := ((coveringTestsWidth ifNil: [340]) + deltaPixels) max: 140.
	coveringTestsWidth := coveringTestsWidth min: 900.
	coveringTestsColumn width: coveringTestsWidth.
	coveringTestsColumn owner ifNotNil: [:r | r layoutChanged].
	self layoutChanged
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:28'
}
SWAPane >> growDataRowBy: deltaPixels [
	"Grow or shrink the data row, driven by the splitter below it. The row shrink-wraps
	its contents until dragged, so the first drag also pins it rigid."
	| newH maxH |
	dataRow ifNil: [^ self].
	dataRow owner ifNil: [^ self].
	maxH := (self height - 140) max: 40.
	newH := (dataRow height + deltaPixels max: 40) min: maxH.
	newH = dataRow height ifTrue: [^ self].
	dataRow vResizing: #rigid; height: newH.
	self layoutChanged
]

{
	#category : #source,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:21'
}
SWAPane >> growDetailsPaneBy: deltaPixels [
	"From the splitter right of the details box. Its width is kept by the box's column."
	| column |
	column := (detailsPane ifNil: [^ self]) owner ifNil: [^ self].
	column width: (((column width + deltaPixels) max: 120) min: 900).
	sourceRow ifNotNil: [:row | row layoutChanged].
	self layoutChanged.
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/16/2026 11:21'
}
SWAPane >> growMarksPanelBy: deltaPixels [
	"Widen (positive = dragging the splitter RIGHT) or narrow (negative) the
	left-docked Marks column by deltaPixels, from the SWASplitter drag. Clamped to a
	sane range; the view (spaceFill) absorbs the change. Relays out the body row."
	marksPanel ifNil: [^ self].
	marksWidth := ((marksWidth ifNil: [260]) + deltaPixels) max: 140.
	marksWidth := marksWidth min: 900.
	marksPanel width: marksWidth.
	marksPanel owner ifNotNil: [:r | r layoutChanged].
	self layoutChanged
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:26'
}
SWAPane >> growPackagesListBy: deltaPixels [
	"Taller (positive = dragging the splitter DOWN) or shorter, from the SWASplitter
	drag. The marks list below is spaceFill and absorbs the change, so the lower bound
	is all that keeps a row visible and the upper bound all that keeps the marks list
	from vanishing."
	packagesList ifNil: [^ self].
	packagesHeight := ((packagesHeight ifNil: [84]) + deltaPixels) max: 40.
	packagesHeight := packagesHeight min: 600.
	packagesList height: packagesHeight.
	packagesList owner ifNotNil: [:r | r layoutChanged].
	self layoutChanged
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> growReviewedListBy: deltaPixels [
	"Dragging the splitter down (positive) makes the reviewed list shorter."

	reviewedList ifNil: [^ self].
	reviewedHeight := (((reviewedHeight ifNil: [120]) - deltaPixels) max: 40) min: 600.
	reviewedList height: reviewedHeight.
	self layoutChanged.
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/30/2026 12:11'
}
SWAPane >> growSourceRowBy: deltaPixels [
	"Grow (deltaPixels > 0) or shrink the Show row's height by the given amount,
	driven by the splitter handle. Clamped to [120 .. panelHeight - 140] so the row
	stays usable and never swallows the treemap view above it."
	| newH maxH |
	sourceRow ifNil: [^ self].
	sourceRow owner ifNil: [^ self].
	maxH := (self height - 140) max: 120.
	newH := (sourceRow height + deltaPixels max: 120) min: maxH.
	newH = sourceRow height ifTrue: [^ self].
	sourceRow height: newH.
	sourceMorph ifNotNil: [sourceMorph height: newH].
	self layoutChanged
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:25'
}
SWAPane >> handChromeTo: aHost [
	| column |
	headerRow ifNil: [^ self].
	column := self newChromeRow
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		cellInset: 0;
		yourself.
	self chromeMorphs do: [:each | column addMorphBack: each].
	aHost showFlap: #header morph: column.
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 16:57'
}
SWAPane >> hasDataPanel [
	^ view notNil and: [(view respondsTo: #hasDataPanel) and: [view hasDataPanel]]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> hasLiveRun [
	^ liveTally notNil
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 17:45'
}
SWAPane >> headerNaturalWidth [
	"The width the button bar needs to fit ALL its buttons on a SINGLE row: the sum
	of every button's width plus the inter-cell inset, with a little margin. Used to
	set the enclosing window's minimum width so buttons can never be clipped off the
	right edge (the bar still WRAPS at any width above this floor; this just stops the
	window getting narrower than one full row)."
	| inset margin |
	headerRow ifNil: [^ 200].
	inset := 6.
	margin := 24.
	^ margin + (headerRow submorphs inject: 0 into: [:sum :m | sum + m width + inset])
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:28'
}
SWAPane >> hideDataTab [
	"Remove the collapsed 'Data' flap tab (called when the data row opens)."
	dataTab ifNotNil: [dataTab delete. dataTab := nil]
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 11:09'
}
SWAPane >> hideMarksTab [
	"Remove the vertical Marks tab from the body row (called when the flap opens)."
	marksTab ifNotNil: [marksTab delete. marksTab := nil]
]

{
	#category : #'source - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:24'
}
SWAPane >> hideSourceTab [
	"Remove the collapsed 'Source' flap tab (called when the source row opens)."
	sourceTab ifNotNil: [sourceTab delete. sourceTab := nil]
]

{
	#category : #'as yet unclassified',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 10:52'
}
SWAPane >> iconButtonGraphic: aForm action: aSelector [
	"A header button showing aForm as its icon that sends aSelector to THIS panel.
	Sized (via border padding) to match the height of a text #buttonLabelled: button
	so icon and text buttons line up in the header row."
	| button refHeight |
	button := IconicButton new
		labelGraphic: aForm;
		color: (Color gray: 0.3);
		borderWidth: 0;
		target: self;
		actionSelector: aSelector;
		hResizing: #rigid; vResizing: #rigid;
		yourself.
	"Pad top/bottom so the button matches a text button's height."
	refHeight := (self buttonLabelled: 'X' action: nil) fullBounds height.
	button extent: (button fullBounds extent max: (button fullBounds width @ refHeight)).
	^ button
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> importCoverage [
	"Button action (code map only): load a smalltalkCI Coveralls JSON file
	(coveralls_results.json) and overlay it as boolean coverage. Lets you view
	coverage produced by CI -- or a separate smalltalkCI run -- without re-running
	tests in this image."
	| path cov |
	(self treemap isKindOf: SWACodeTreemapMorph) ifFalse: [^ self].
	path := self
		request: 'Path to Coveralls JSON (coveralls_results.json):'
		initialAnswer: ''.
	(path isNil or: [path isEmpty]) ifTrue: [^ self].
	[cov := SWACoverage fromCoverallsFile: path withBlanksTrimmed]
		on: Error do: [:e |
			^ self treemapCoverageStatus: 'Coverage import failed: ', e messageText].
	self treemap showCoverage: cov.
	self treemapCoverageStatus: 'Coverage (imported): ', cov resultMap size printString,
		' methods covered'.
	self refresh
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 11:03'
}
SWAPane >> importData [
	"Unified Load button for the Code Map: open a *.json file chooser and overlay
	whatever kind of analysis data it holds, switching the view's color mode to
	match. Dispatch is by the JSON marker, so one button handles all kinds:
	  'SWACoverageData/1'    -> coverage overlay (green covered + blue tests)
	  'SWADuplicationData/1' -> duplication overlay (#duplication color mode)
	  'SWATopicData/1'       -> topic dataset (dominant-topic hue families)
	  'SWAGitChurnData/1'    -> git churn (commits / changed lines / recency / authors)
	  space tally (kind=classSummary, or a node tree) -> per-class byte coloring
	Coverage/duplication/topic are image-independent ('Class>>selector'-keyed) and may
	be generated offline; space-tally JSON comes from SWASpaceTally>>writeToFile: (node
	tree) or SWASpaceTallyClassSummary>>writeToFile: (flat class census).

	Every load is ALSO retained as a named SWADataset, so loading twice gives two
	coexisting, switchable Color-menu entries."
	| path |
	(self treemap isKindOf: SWACodeTreemapMorph) ifFalse: [^ self].
	path := self chooseJsonFilePrompt: 'Load analysis JSON from:'.
	path ifNil: [^ self].
	^ self loadJsonFile: path
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> isFlap: aKey showing: aMorphOrNil [
	"A hosted flap is mounted in a world only while the host is in one."
	aMorphOrNil ifNil: [^ false].
	^ flapHost
		ifNil: [aMorphOrNil owner notNil]
		ifNotNil: [:host | host hasFlap: aKey]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 16:56'
}
SWAPane >> isRecordingTrace [
	^ liveTally notNil and: [liveTally isTraceRun]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> isSelectedRow: anIndex in: items [

	(anIndex between: 1 and: items size) ifFalse: [^ false].
	^ marksSelectedKeys notNil and: [marksSelectedKeys includes: (items at: anIndex)]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 15:55'
}
SWAPane >> labelForStructureKey: aKey [
	"Human-readable window label for a namespaced structure key ('<dataset> -- <structure>'),
	or a fallback."
	(aKey asString beginsWith: 'alt/') ifTrue: [
		self codeMapView ifNotNil: [:base |
			base alternateStructures do: [:st |
				(self alternateStructureKeyFor: st) == aKey ifTrue: [^ st label]]]].
	self structureDatasets do: [:ds |
		ds structures do: [:st |
			(self structureKeyFor: ds structure: st) == aKey ifTrue: [
				^ (ds name ifNil: ['?']), ' -- ', st label]]].
	^ 'Structure'
]

{
	#category : #layout,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:29'
}
SWAPane >> layoutChanged [
	"After the pane relays out, re-pin every floating flap tab -- none is a layout
	participant, so each must be repositioned explicitly:
	  Marks (left):   collapsed tab over the view, open collapse tab over the panel;
	  Source (bottom): collapsed tab over the view, open collapse tab over the row;
	Data (top):      collapsed tab over the view, open collapse tab over the row."
	super layoutChanged.
	self positionMarksTab.
	self positionMarksCollapseTab.
	self positionSourceTab.
	self positionSourceCollapseTab.
	self positionDataTab.
	self positionDataCollapseTab
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 7/1/2026 10:07'
}
SWAPane >> loadCoverageJson: json [
	"Legacy entry: overlay coverage without a dataset name (keeps old callers working)."
	^ self loadCoverageJson: json name: 'coverage'
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 17:39'
}
SWAPane >> loadCoverageJson: json name: aName [
	"Overlay an already-parsed SWACoverageData JSON object (see #importData) as a
	retained, named SWADataset and make it the ACTIVE data source (shared tail
	#addCoverageDataset:name:). Its metrics ('By coverage', and 'By call' when the
	file has invocation data) stay selectable in the menus, and loading twice yields
	distinct entries you switch between instantly, no reload.

	Deliberately does NOT touch the legacy single-ivar coverage overlay."
	| data |
	data := SWACoverageData new.
	data loadFromJson: json.
	^ self addCoverageDataset: data name: aName
]

{
	#category : #duplication,
	#'squeak_changestamp' : 'MCPServer 7/1/2026 10:07'
}
SWAPane >> loadDuplicationJson: json [
	"Legacy entry: overlay duplication without a dataset name."
	^ self loadDuplicationJson: json name: 'duplication'
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 17:39'
}
SWAPane >> loadDuplicationJson: json name: aName [
	"Overlay an already-parsed SWADuplicationData JSON object as a retained, named
	SWADataset and make it the ACTIVE data source (shared tail
	#addDuplicationDataset:name:). Purely a dataset -- does NOT touch the legacy
	dupScores overlay."
	| data |
	data := SWADuplicationData new.
	data loadFromJson: json.
	^ self addDuplicationDataset: data name: aName
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:18'
}
SWAPane >> loadJsonFile: aPath [
	"Load the analysis JSON at aPath into this Code Map, dispatching by its format
	marker exactly like the Load button (#importData) -- coverage / duplication /
	topic / space-tally -- but WITHOUT the file chooser. Answers self.

	Factored out of #importData so programmatic callers (e.g. the Apps-menu
	generators that open a map on their freshly-written JSON) share one code path."
	| tm contents json format |
	tm := self treemap.
	(tm isKindOf: SWACodeTreemapMorph) ifFalse: [^ self].
	[contents := (FileStream readOnlyFileNamed: aPath) contentsOfEntireFile.
	 json := Json readFrom: contents readStream]
		on: Error do: [:e | ^ self treemapCoverageStatus: 'Load failed: ', e messageText].
	(SWASpaceTallyClassSummary isSpaceTallyJson: json)
		ifTrue: [^ self loadSpaceTallyJson: json name: (self datasetNameFor: aPath)].
	format := (json at: 'format' ifAbsent: ['']) asString.
	(format beginsWith: 'SWADuplicationData')
		ifTrue: [^ self loadDuplicationJson: json name: (self datasetNameFor: aPath)].
	(format beginsWith: 'SWATopicData')
		ifTrue: [^ self loadTopicJson: json name: (self datasetNameFor: aPath)].
	(format beginsWith: 'SWACompositionData')
		ifTrue: [^ self addCompositionDataset: (SWACompositionData fromJson: json)
			name: (self datasetNameFor: aPath)].
	(format beginsWith: 'SWAGitChurnData')
		ifTrue: [^ self addGitChurnDataset: (SWAGitChurnData fromJson: json)
			name: (self datasetNameFor: aPath)].
	^ self loadCoverageJson: json name: (self datasetNameFor: aPath)
]

{
	#category : #'marks - persistence',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> loadMarks [
	"Prompt for a JSON marks file and REPLACE the current marks + comments with it.
	Clears the local selection since the keys change; all panes refresh via notifyPanes.
	The pattern is a String (';'/CR/LF-separated globs), NOT an Array."
	| name n |
	name := self chooseMarksFileLabelled: 'Load marks from file'.
	name ifNil: [^ self].
	n := SWAMarkSet default loadFromFile: name.
	marksSelectedKeys := Set new.
	marksPrimaryIndex := 0.
	commentEditKey := nil.
	self flashMarksMessage: 'Loaded ', n printString,
		' mark(s) from ', (FileDirectory localNameFor: name)
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> loadReviewed [
	"Prompt for a JSON file and REPLACE the reviewed set + comments with it."
	| name n |
	name := self chooseMarksFileLabelled: 'Load reviewed marks from file'.
	name ifNil: [^ self].
	n := SWAMarkSet reviewed loadFromFile: name.
	marksSelectedKeys := Set new.
	marksPrimaryIndex := 0.
	commentEditKey := nil.
	self flashMarksMessage: 'Loaded ', n printString,
		' reviewed mark(s) from ', (FileDirectory localNameFor: name)
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:21'
}
SWAPane >> loadSpaceTallyJson: json name: aName [
	"Overlay an already-parsed space-tally JSON object (see #importData) as a
	retained, named #spaceTally SWADataset and make it the ACTIVE data source,
	applying its fitting defaults (color by instance bytes; size left intrinsic).

	Accepts EITHER flavor: a flat class-summary census (kind = classSummary) or a
	full node tree, aggregated per class on load. When loaded from a node tree, the
	dataset also RETAINS the reconstructed tree (structureRoot), so it can later BE
	the map's base structure via the Tree button. Its metrics -- 'By instance bytes'
	and 'By retained bytes' -- stay selectable in the Color/Size menus."
	| tm ds |
	tm := self treemap.
	ds := tm addDataset: (SWADataset spaceTallyFromJsonObject: json named: aName).
	tm selectDataset: ds.
	self treemapCoverageStatus: 'Space tally (', ds name, '): ',
		ds source classCount printString, ' classes',
		(ds providesStructure ifTrue: [' (Tree available)'] ifFalse: ['']).
	self refresh
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/15/2026 10:51'
}
SWAPane >> loadTopicJson: json name: aName [
	"Load an already-parsed SWATopicData JSON object (see #importData) as a retained,
	named #topic SWADataset via the shared tail #addTopicDataset:name:. Refactors the
	old special-case topic load (SWAPane class>>openTopics:onPackageNamed:) into the
	same dataset path as coverage/duplication, so topic color is a switchable dataset
	metric like the rest -- no legacy #topic mode needed."
	| data |
	data := SWATopicData new loadFromJson: json.
	^ self addTopicDataset: data name: aName
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> markSetForKey: aKey [
	"Comments and removal must act on the set that owns the row, not always on #default."

	(SWAMarkSet reviewed includes: aKey) ifTrue: [^ SWAMarkSet reviewed].
	^ SWAMarkSet default
]

{
	#category : #'marks - persistence',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/27/2026 18:54'
}
SWAPane >> marksBurgerMenu: aMenu [
	"The 'burger' menu that replaces the Copy/Clear button row. Bundles the
	clipboard/clear actions together with Save/Load to a JSON sidecar file and
	'Class diagram of marks' (a live diagram of the marked classes). The reviewed set
	gets its own section: it is a separate set with its own sidecar file."
	| n |
	n := (marksSelectedKeys ifNil: [Set new]) size.
	aMenu addTitle: 'Marks'.
	n > 0
		ifTrue: [aMenu add: 'Copy selected (', n printString, ')' target: self selector: #copyMarks]
		ifFalse: [aMenu add: 'Copy all' target: self selector: #copyMarks].
	aMenu add: 'Clear' target: self selector: #clearMarks.
	aMenu add: self focusMarkedLabel target: self selector: #toggleFocusMarked.
	aMenu addLine.
	aMenu add: 'Class diagram of marks (live)' target: self selector: #openMarksClassDiagram.
	((view respondsTo: #supportsContext) and: [view supportsContext]) ifTrue: [
		aMenu add: 'Context of marks' target: view selector: #centreContextOnMarks].
	aMenu addLine.
	aMenu add: 'Save to file...' target: self selector: #saveMarks.
	aMenu add: 'Load from file...' target: self selector: #loadMarks.
	aMenu addLine.
	aMenu add: 'Copy reviewed (', SWAMarkSet reviewed size printString, ')'
		target: self selector: #copyReviewed.
	aMenu add: 'Clear reviewed' target: self selector: #clearReviewed.
	aMenu add: 'Save reviewed to file...' target: self selector: #saveReviewed.
	aMenu add: 'Load reviewed from file...' target: self selector: #loadReviewed.
	^ aMenu
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/21/2026 18:18'
}
SWAPane >> marksChanged [
	"The global SWAMarkSet changed: flush this view's marked-node cache, repaint the
	view + its overlay (green borders), and refresh the Marks list panel if shown.
	Called on every open pane by SWAMarkSet>>notifyPanes."
	(view respondsTo: #flushMarksCache) ifTrue: [view flushMarksCache].
	(view respondsTo: #updateReviewMarkers) ifTrue: [view updateReviewMarkers].
	view ifNotNil: [view changed].
	((view respondsTo: #overlayMorph) and: [view overlayMorph notNil])
		ifTrue: [view overlayMorph changed].
	self updateMarksList
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/21/2026 18:19'
}
SWAPane >> marksDetailsText [
	"Read-only details for the mark currently being edited (primary/last-clicked row):
	its key, what KIND of node it is (class/package/method/space-tally/...), plus the
	recorded provenance (kind of visualization, dataset, root scope). Shown in the small
	pane above the comment editor."
	| prov |
	commentEditKey ifNil: [^ 'Select a mark to see where it was made.' asText].
	prov := (self markSetForKey: commentEditKey)
		ifNil: [^ 'Select a mark to see where it was made.' asText]
		ifNotNil: [:set | set provenanceAt: commentEditKey].
	prov ifNil: [^ (commentEditKey, String cr, '(no provenance recorded)') asText].
	^ (String streamContents: [:s |
		s nextPutAll: commentEditKey; cr.
		(prov at: 'nodeKind' ifAbsent: [nil]) ifNotNil: [:v |
			s nextPutAll: 'Kind: '; nextPutAll: v; cr].
		(prov at: 'viewLabel' ifAbsent: [nil]) ifNotNil: [:v |
			s nextPutAll: 'View: '; nextPutAll: v; cr].
		(prov at: 'datasetName' ifAbsent: [nil]) ifNotNil: [:v |
			s nextPutAll: 'Dataset: '; nextPutAll: v.
			(prov at: 'datasetKind' ifAbsent: [nil]) ifNotNil: [:k |
				s nextPutAll: ' ('; nextPutAll: k; nextPut: $)].
			s cr].
		(prov at: 'rootScope' ifAbsent: [nil]) ifNotNil: [:v |
			s nextPutAll: 'Root scope: '; nextPutAll: v; cr]]) asText
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> marksListItems [

	^ SWAMarkSet default keys asArray
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:45'
}
SWAPane >> marksListMenu: aMenu [
	"Right-click context menu for the Marks list. Copy and Remove act on the current
	multi-selection when there is one, otherwise on all marks; the labels say which.
	'Show' reveals the primary (last-clicked) mark in a real view -- reusing an open pane
	of the recorded kind+scope or best-effort spawning one -- and selects the node there."
	| n |
	n := (marksSelectedKeys ifNil: [Set new]) size.
	aMenu addTitle: 'Marks'.
	commentEditKey ifNotNil: [
		aMenu add: 'Show in a view' target: self selector: #showSelectedMark.
		aMenu addLine].
	n > 0
		ifTrue: [
			aMenu add: 'Copy selected (', n printString, ') to clipboard' target: self selector: #copyMarks.
			aMenu addLine.
			aMenu add: 'Remove selected (', n printString, ')' target: self selector: #removeSelectedMark.
			aMenu add: 'Clear all' target: self selector: #clearAllMarks]
		ifFalse: [
			aMenu add: 'Copy all to clipboard' target: self selector: #copyMarks.
			aMenu addLine.
			aMenu add: 'Clear all' target: self selector: #clearAllMarks].
	^ aMenu
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> marksListSelectionAt: anIndex [

	^ self isSelectedRow: anIndex in: self marksListItems
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> marksListSelectionAt: anIndex put: aBoolean [

	self selectRow: anIndex in: self marksListItems put: aBoolean.
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/16/2026 11:36'
}
SWAPane >> marksPrimaryIndex [
	"The primary-selection row index for the Marks list (drives the comment editor).
	0 = none."
	^ marksPrimaryIndex ifNil: [0]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> marksPrimaryIndex: anIndex shifted: shifted controlled: controlled [

	marksPrimaryIndex := self
		clickRow: anIndex
		in: self marksListItems
		shifted: shifted
		controlled: controlled
		from: self marksPrimaryIndex.
	reviewedPrimaryIndex := 0.
	self refreshMarksLists.
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/20/2026 14:06'
}
SWAPane >> maskableDatasets [
	"The retained datasets eligible as mask OPERANDS: those whose source can answer
	a touched-method key set (#coveredMethodKeys) -- i.e. call tally / coverage /
	other masks. The basis for the Data-menu 'Mask (B \ A)' submenus."
	| tm |
	tm := self treemap.
	tm ifNil: [^ #()].
	(tm respondsTo: #datasets) ifFalse: [^ #()].
	^ tm datasets select: [:ds | ds source respondsTo: #coveredMethodKeys]
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane >> metaInfoContents [
	"Meta-info string from the view, or nil if unsupported."
	^ (view respondsTo: #metaInfoString)
		ifTrue: [view metaInfoString]
		ifFalse: [nil]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> morphViewInto: aViewMorph [
	"Replace the panel's inner view with aViewMorph and rebuild the chrome around it,
	in place, keeping this panel (and its enclosing window) put. The previously
	displayed view is only REMOVED from the panel, not destroyed -- it lives on in
	structureViews for switching back.

	Detach the old view so clearing submorphs can't delete it; reset the lazily-built
	chrome ivars so #setView: builds a fresh set; then re-run #setView:."
	| oldView |
	oldView := view.
	oldView ifNotNil: [oldView delete].  "detach from this panel; morph object survives"
	"Hosted flaps belong to the old view; #switchToCodeView: reopens them for the new one."
	flapHost ifNotNil: [:host | host hideFlaps].
	self removeAllMorphs.
	"Drop references to the old chrome morphs so setView: rebuilds them cleanly."
	headerRow := breadcrumbMorph := selectionPathMorph := metaInfoMorph := runInfoMorph := nil.
	sourceMorph := detailsPane := detailsTitle := sourceRow := nil.
	coveringTestsPane := coveringTestsTitle := sourceSplitter := nil.
	depthToggle := fullButton := nil.
	bodyRow := marksPanel := marksList := marksButton := nil.
	marksSplitter := commentField := nil.
	reviewedList := marksTitleMorph := reviewedTitleMorph := nil.
	self setView: aViewMorph.
	self layoutChanged.
	aViewMorph changed
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 10:53'
}
SWAPane >> newChromeRow [
	"An empty left-to-right, width-filling, shrink-wrap-height row used for the
	header button bar, the breadcrumb line, and the body row (callers tweak wrapping
	/ direction as needed)."
	^ Morph new
		color: (Color gray: 0.15);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		cellPositioning: #leftCenter;
		cellInset: 6;
		hResizing: #spaceFill;
		vResizing: #shrinkWrap;
		yourself
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 15:41'
}
SWAPane >> newCodeView: aKey [
	^ (Smalltalk at: (self codeViewSpecs detect: [:each | each first == aKey]) third) new
]

{
	#category : #'covering tests pane',
	#'squeak_changestamp' : 'MCPServer 7/1/2026 14:36'
}
SWAPane >> newCoveringTestsPane [
	"A titled list pane (right of the source pane) showing, for the selected method,
	the tests/TestCases that cover it -- or, for a selected test, the methods it
	covers -- or, for a container under a duplication dataset, the aggregated
	near-duplicates. Clicking an entry navigates / previews. The column WIDTH is
	resizable via the SWAListSplitter to its left (see #newSourceRow)."
	| column list |
	coveringTestsTitle := StringMorph new
		contents: 'Coverage';
		font: ((TextStyle default fontOfPointSize: 11) emphasized: 1);
		color: (Color gray: 0.9);
		hResizing: #spaceFill; vResizing: #rigid;
		yourself.
	list := PluggableListMorph
		on: self
		list: #provenanceList
		selected: #provenanceIndex
		changeSelected: #provenanceIndex:.
	list
		color: (Color gray: 0.1);
		textColor: (Color gray: 0.92);
		hResizing: #spaceFill; vResizing: #spaceFill.
	(list respondsTo: #highlightColor:) ifTrue: [list highlightColor: (Color h: 210 s: 0.6 v: 0.6)].
	coveringTestsPane := list.
	coveringTestsWidth ifNil: [coveringTestsWidth := 340].
	column := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		hResizing: #rigid; vResizing: #spaceFill;
		width: coveringTestsWidth;
		yourself.
	column addMorphBack: coveringTestsTitle; addMorphBack: list.
	coveringTestsColumn := column.
	^ column
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:42'
}
SWAPane >> newDataRow [
	"The data row: the view's own controls, plus an empty strip beneath them for the
	floating collapse tab. Centred on the bottom edge of a ONE-LINE row that tab would
	sit on top of the fields; over the Source pane it covers nothing, so only this
	flap needs the strip."
	| row handleStrip |
	row := Morph new
		color: (Color gray: 0.15);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		cellInset: 0;
		hResizing: #spaceFill;
		vResizing: #shrinkWrap;
		yourself.
	handleStrip := Morph new
		color: Color transparent;
		hResizing: #spaceFill;
		vResizing: #rigid;
		height: 24;
		yourself.
	row addMorphBack: (view dataPanelFor: self).
	row addMorphBack: handleStrip.
	^ row
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 14:59'
}
SWAPane >> newDetailsPane [
	"A titled, fixed-width box (left of the source pane in Show mode) showing the
	selected node's details -- the same info as the second header line, but laid out
	multi-line and WITHOUT the covered-methods/tests provenance (that has its own
	pane). Only meaningful for views answering #detailInfoString."
	| column box |
	detailsTitle := StringMorph new
		contents: 'Details';
		font: ((TextStyle default fontOfPointSize: 11) emphasized: 1);
		color: (Color gray: 0.9);
		hResizing: #spaceFill; vResizing: #rigid;
		yourself.
	box := TextMorph new
		contents: (self detailInfoContents ifNil: ['']);
		backgroundColor: (Color gray: 0.1);
		hResizing: #spaceFill; vResizing: #spaceFill;
		yourself.
	box textColor: (Color gray: 0.92).
	detailsPane := box.
	column := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		hResizing: #rigid; vResizing: #spaceFill;
		width: 260;
		yourself.
	column addMorphBack: detailsTitle; addMorphBack: box.
	^ column
]

{
	#category : #'as yet unclassified',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:18'
}
SWAPane >> newFlapTabLabelled: aLabelString on: anActionSelector balloon: aBalloonString edge: anEdge [
	"Build a compact, half-transparent flap 'pull-tab' bearing aLabelString that sends
	anActionSelector to the pane when clicked. Shared by every flap (Marks/Details, in
	both their collapsed and open states). Orientation follows anEdge:
	  #left / #right  -> text rotated 270 degrees (reads bottom-to-top, the vertical
	                     left-edge convention),
	  #top / #bottom  -> text horizontal.
	The tab is sized to its (rotated) label so the word is fully shown. Positioning is
	done separately by #positionFlapTab:onEdge:of:."
	| label content tab |
	label := StringMorph new
		contents: aLabelString;
		font: ((TextStyle default fontOfPointSize: 11) emphasized: 1);
		color: (Color gray: 0.9);
		yourself.
	content := (anEdge = #left or: [anEdge = #right])
		ifTrue: [(TransformationMorph new asFlexOf: label) rotationDegrees: 270; yourself]
		ifFalse: [label].
	tab := Morph new
		color: ((Color gray: 0.22) alpha: 0.5);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		listCentering: #center;
		wrapCentering: #center;
		cellPositioning: #center;
		cellInset: 0;
		hResizing: #rigid; vResizing: #rigid;
		extent: content fullBounds extent + (anEdge = #bottom ifTrue: [8 @ 4] ifFalse: [0 @ 0]);
		disableTableLayout: true;
		yourself.
	tab addMorphBack: content.
	tab setBalloonText: aBalloonString.
	tab on: #mouseUp send: anActionSelector to: self.
	^ tab
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 10:53'
}
SWAPane >> newInfoLine: aString font: aFont color: aColor [
	"A single-line, width-filling StringMorph used for the breadcrumb / path / info
	rows in the chrome. aString nil is treated as empty."
	^ StringMorph new
		contents: (aString ifNil: ['']);
		font: aFont;
		color: aColor;
		hResizing: #spaceFill; vResizing: #rigid;
		yourself
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:18'
}
SWAPane >> newMarksCollapseButton [
	"The OPEN panel's collapse control: the SAME vertical 'Marks' tab as the collapsed
	floater. It floats over the panel content's left edge (positioned by
	#positionMarksCollapseTab) and collapses the flap on click (#collapseMarks)."
	^ self newVerticalMarksTabOn: #collapseMarks balloon: 'Hide Marks'
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:35'
}
SWAPane >> newMarksPanel [
	"Build the left-hand Marks panel. The content column (burger-menu row, then the
	Packages section, then a
	MULTI-SELECT list of the global mark keys and one of the review sign-offs, each
	under a title row with its count and a Load button, then a comment editor) fills the WHOLE
	panel width; the vertical 'Marks' collapse tab (#newMarksCollapseButton) FLOATS
	over the content's left edge, overlapping into the list rather than taking its own
	column, and is centred vertically by #positionMarksCollapseTab. Clicking the tab
	collapses the flap. PLAIN click on a row replaces the selection, SHIFT ranges, CTRL
	toggles (via the global SWAMarksClickFilter). The burger menu bundles Copy/Clear +
	Save/Load to a JSON sidecar file. Comments persist in SWAMarkSet."
	| panel column burgerRow burger commentTitle detailsTitleMorph |
	marksSelectedKeys ifNil: [marksSelectedKeys := Set new].
	burger := self iconButtonGraphic: MenuIcons smallJustifiedIcon action: #openMarksBurgerMenu.
	burger setBalloonText: 'Marks menu: Copy, Clear, Save, Load'.
	burgerRow := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		vResizing: #shrinkWrap; hResizing: #spaceFill;
		cellInset: 4;
		wrapCentering: #center; cellPositioning: #rightCenter;
		yourself.
	burgerRow addMorphBack: burger.
	marksList := SWAMarksListMorph
		on: self
		list: #marksListItems
		primarySelection: #marksPrimaryIndex
		changePrimarySelection: #marksPrimaryIndex:shifted:controlled:
		listSelection: #marksListSelectionAt:
		changeListSelection: #marksListSelectionAt:put:
		menu: #marksListMenu:
		keystroke: nil.
	marksList
		hResizing: #spaceFill; vResizing: #spaceFill;
		color: Color white;
		textColor: Color black.
	reviewedList := SWAMarksListMorph
		on: self
		list: #reviewedListItems
		primarySelection: #reviewedPrimaryIndex
		changePrimarySelection: #reviewedPrimaryIndex:shifted:controlled:
		listSelection: #reviewedListSelectionAt:
		changeListSelection: #reviewedListSelectionAt:put:
		menu: #reviewedListMenu:
		keystroke: nil.
	reviewedList
		hResizing: #spaceFill; vResizing: #rigid;
		height: (reviewedHeight ifNil: [reviewedHeight := 120]);
		color: Color white;
		textColor: Color black.
	detailsTitleMorph := StringMorph new
		contents: 'Origin';
		font: (TextStyle default fontOfPointSize: 10);
		color: (Color gray: 0.7);
		hResizing: #spaceFill; vResizing: #rigid;
		yourself.
	marksDetailsMorph := PluggableTextMorph
		on: self
		text: #marksDetailsText
		accept: nil.
	marksDetailsMorph
		hResizing: #spaceFill; vResizing: #rigid;
		height: 66;
		askBeforeDiscardingEdits: false.
	marksDetailsMorph textMorph readOnly: true.
	commentTitle := StringMorph new
		contents: 'Comment (Cmd+S to save)';
		font: (TextStyle default fontOfPointSize: 10);
		color: (Color gray: 0.7);
		hResizing: #spaceFill; vResizing: #rigid;
		yourself.
	commentField := PluggableTextMorph
		on: self
		text: #commentFieldText
		accept: #acceptComment:.
	commentField
		hResizing: #spaceFill; vResizing: #rigid;
		height: 70.
	column := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		cellInset: 2;
		hResizing: #spaceFill; vResizing: #spaceFill;
		yourself.
	column
		addMorphBack: burgerRow;
		addMorphBack: self newPackagesSection;
		addMorphBack: (SWASplitter horizontal
			resizeAction: [:d | self growPackagesListBy: d];
			yourself);
		addMorphBack: (self
			newMarksSectionRow: (marksTitleMorph := self newMarksSectionTitle)
			load: #loadMarks
			balloon: 'Load marks from a JSON file');
		addMorphBack: marksList;
		addMorphBack: (SWASplitter horizontal
			resizeAction: [:d | self growReviewedListBy: d];
			yourself);
		addMorphBack: (self
			newMarksSectionRow: (reviewedTitleMorph := self newMarksSectionTitle)
			load: #loadReviewed
			balloon: 'Load review sign-offs from a JSON file');
		addMorphBack: reviewedList;
		addMorphBack: detailsTitleMorph;
		addMorphBack: marksDetailsMorph;
		addMorphBack: commentTitle;
		addMorphBack: commentField.
	panel := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		cellPositioning: #topLeft;
		cellInset: 0;
		hResizing: #rigid; vResizing: #spaceFill;
		width: (marksWidth ifNil: [260]);
		yourself.
	"Content fills the whole panel; the collapse tab floats over its left edge."
	panel addMorphBack: column.
	marksCollapseTab := self newMarksCollapseButton.
	panel addMorphFront: marksCollapseTab.
	^ panel
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> newMarksSectionRow: aTitleMorph load: aSelector balloon: aString [

	| load row |
	load := self buttonLabelled: 'Load' action: aSelector.
	load setBalloonText: aString.
	row := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		vResizing: #shrinkWrap; hResizing: #spaceFill;
		cellInset: 3;
		wrapCentering: #center; cellPositioning: #leftCenter;
		yourself.
	^ row
		addMorphBack: aTitleMorph;
		addMorphBack: load;
		yourself
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> newMarksSectionTitle [

	^ StringMorph new
		font: (TextStyle default fontOfPointSize: 10);
		color: (Color gray: 0.7);
		hResizing: #spaceFill; vResizing: #rigid;
		yourself
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:18'
}
SWAPane >> newMarksTab [
	"The COLLAPSED-state floating Marks tab: the shared vertical 'Marks' tab that OPENS
	the flap. Floating flags (#disableTableLayout: true, #rigid) are set by the generic
	builder; it is positioned by #positionMarksTab over the treemap's left edge."
	^ self newVerticalMarksTabOn: #openMarks balloon: 'Show Marks'
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> newPackagesSection [
	"The Packages section at the top of the Marks panel: a title row carrying the count
	and [+] / [-], then the list of packages the map is showing.

	The package set used to be reachable only through the pane's burger menu, so the
	scope of everything on screen was invisible. Height is rigid: this is a short list
	that must not compete with the marks below it for the panel.

	Every action is a button, not just a menu item: right-click menus are awkward in
	the XR Morphic world, so the list has to be operable by pointing alone. The buttons
	get their own row because title plus buttons needs 281pt against a 260pt panel."
	| column titleRow buttonRow plus minus reset default |
	packagesTitleMorph := StringMorph new
		contents: 'Packages';
		font: (TextStyle default fontOfPointSize: 10);
		color: (Color gray: 0.7);
		hResizing: #spaceFill; vResizing: #rigid;
		yourself.
	plus := self buttonLabelled: '+' action: #addPackageHere.
	plus setBalloonText: 'Add a package'.
	minus := self buttonLabelled: '-' action: #removePackageHere.
	minus setBalloonText: 'Remove the selected package'.
	reset := self buttonLabelled: 'Reset' action: #resetPackagesHere.
	reset setBalloonText: 'Back to the stored working set'.
	default := self buttonLabelled: 'Default' action: #savePackagesHere.
	default setBalloonText: 'Make this package list the default every new map opens on'.
	titleRow := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		vResizing: #shrinkWrap; hResizing: #spaceFill;
		cellInset: 3;
		wrapCentering: #center; cellPositioning: #leftCenter;
		yourself.
	titleRow addMorphBack: packagesTitleMorph.
	buttonRow := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		vResizing: #shrinkWrap; hResizing: #spaceFill;
		cellInset: 3;
		wrapCentering: #center; cellPositioning: #leftCenter;
		yourself.
	buttonRow
		addMorphBack: plus;
		addMorphBack: minus;
		addMorphBack: reset;
		addMorphBack: default.
	packagesList := PluggableListMorph
		on: self
		list: #packagesListItems
		selected: #packagesIndex
		changeSelected: #packagesIndex:
		menu: #packagesListMenu:
		keystroke: nil.
	packagesList
		hResizing: #spaceFill; vResizing: #rigid;
		height: (packagesHeight ifNil: [packagesHeight := 84]);
		color: Color white;
		textColor: Color black.
	column := Morph new
		color: (Color gray: 0.12);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		cellInset: 2;
		hResizing: #spaceFill; vResizing: #shrinkWrap;
		yourself.
	column
		addMorphBack: titleRow;
		addMorphBack: buttonRow;
		addMorphBack: packagesList.
	self updatePackagesList.
	^ column
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 14:19'
}
SWAPane >> newSearchField [
	"A fixed-size single-line text field for the header bar, WHITE so it reads as an
	editable field, sized to the same height as the header buttons, with a little
	top-left padding so the text isn't jammed against the corner. Typing filters the
	view's entity names live (see #runSearch:).

	Sizing a TextMorph is fiddly: while it is auto-fit it sizes to its CONTENT and
	ignores #extent:. So we FIRST make it rigid (isAutoFit -> false), THEN
	#contents:wrappedTo: to establish the wrap width and turn wrapping on, and only
	then can #extent: pin the exact box. The height is taken from a sample button so
	it always matches the current button chrome."
	| field w h |
	w := 260.
	h := (self buttonLabelled: 'Ag' action: #yourself) height.
	field := SWASearchFieldMorph new
		panel: self;
		backgroundColor: Color white;
		textColor: Color black;
		hResizing: #rigid; vResizing: #rigid;
		yourself.
	field contents: '' wrappedTo: w.
	field extent: w @ h.
	"Top-left text padding (left@top right@bottom)."
	field margins: (6 @ 4 corner: 4 @ 4).
	field setBalloonText: 'Filter entities by name (Esc clears)'.
	searchField := field.
	^ field
]

{
	#category : #building,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 15:59'
}
SWAPane >> newSourceMorph [
	"A syntax-highlighted code pane on the view. Cmd+S saves through the view, which
	refuses anything that is not the live image's source.
	Wrapping is on: unwrapped, a paragraph keeps the width of its unstyled text, and
	Shout's bold selector then breaks inside the word."
	| tm |
	tm := PluggableTextMorphPlus on: view text: #sourceFlapText accept: #acceptSource:notifying:.
	tm useDefaultStyler.
	tm
		wrapFlag: true;
		hResizing: #spaceFill;
		vResizing: #rigid;
		height: 220;
		setText: 'select an item to see its source'.
	^ tm
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:20'
}
SWAPane >> newSourceRow [
	"The bottom (Show-mode) area: a left-to-right row. For the Code Map (which has
	the extra vertical room and a #detailInfoString) it is
	[details box | source pane (spaceFill) | SPLITTER | covering-tests pane]; other
	views get just the source pane (spaceFill). A vertical SWASplitter lets you widen
	the RIGHT-docked list (drag LEFT to grow it) to read long duplicate entries."
	| row |
	sourceMorph ifNil: [sourceMorph := self newSourceMorph].
	row := Morph new
		color: (Color gray: 0.15);
		layoutPolicy: TableLayout new;
		listDirection: #leftToRight;
		cellPositioning: #topLeft;
		cellInset: 4;
		hResizing: #spaceFill; vResizing: #rigid;
		height: 220;
		yourself.
	(view respondsTo: #detailInfoString) ifTrue: [
		row addMorphBack: self newDetailsPane.
		row addMorphBack: (SWASplitter vertical
			resizeAction: [:delta | self growDetailsPaneBy: delta];
			yourself)].
	sourceMorph hResizing: #spaceFill; vResizing: #spaceFill.
	row addMorphBack: sourceMorph.
	(view isKindOf: SWACodeTreemapMorph) ifTrue: [
		row addMorphBack: (SWASplitter vertical
			resizeAction: [:delta | self growCoveringTestsPaneBy: delta negated];
			yourself).
		row addMorphBack: self newCoveringTestsPane].
	^ row
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> newToggleOn: anObject get: aGetter set: aSetter segments: someAssociations [
	"A SWASegmentedToggle in the header's font and button height."
	| sample toggle |
	sample := self buttonLabelled: 'X' action: nil.
	toggle := SWASegmentedToggle new
		target: anObject getSelector: aGetter setSelector: aSetter;
		font: sample firstSubmorph font color: sample firstSubmorph color;
		segments: someAssociations;
		yourself.
	toggle extent: toggle width @ sample height.
	^ toggle
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:18'
}
SWAPane >> newVerticalMarksTabOn: anActionSelector balloon: aString [
	"The Marks flap's vertical (#left-edge) tab: a thin wrapper over the generic
	#newFlapTabLabelled:on:balloon:edge:. Shared by the COLLAPSED floating tab
	(#newMarksTab -> #openMarks) and the OPEN panel's collapse tab
	(#newMarksCollapseButton -> #collapseMarks) so both read identically."
	^ self newFlapTabLabelled: 'Marks' on: anActionSelector balloon: aString edge: #left
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:09'
}
SWAPane >> nextCallTallyName [
	"Mint a unique name for a generated Call Tally, so two tallies collected in the
	same session are distinguishable as mask operands (the mask label reads
	'Call Tally 2 \ Call Tally 1' instead of two identical names)."
	CallTallyCounter := (CallTallyCounter ifNil: [0]) + 1.
	^ 'Call Tally ', CallTallyCounter printString
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 7/29/2026 17:23'
}
SWAPane >> nextCallTimingName [
	"Mint a unique name for a generated Call Timing run. Shares CallTallyCounter with
	#nextCallTallyName on purpose: both kinds end up in the same dataset list and are
	mask-comparable, so their numbering must not collide."
	CallTallyCounter := (CallTallyCounter ifNil: [0]) + 1.
	^ 'Call Timing ', CallTallyCounter printString
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 11:23'
}
SWAPane >> nextCallTraceName [
	"Mint a unique name for a generated Call Trace run. Shares CallTallyCounter with
	the tally and timing names, for the reason given in #nextCallTimingName: they land
	in the same dataset list and must not collide."
	CallTallyCounter := (CallTallyCounter ifNil: [0]) + 1.
	^ 'Call Trace ', CallTallyCounter printString
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> notifyFollowers [
	followers ifNil: [^ self].
	followers do: [:each | each world ifNotNil: [each followLeader]].
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 16:55'
}
SWAPane >> openData [
	"Open the Data flap: hide the top tab and dock the data row ABOVE the body row,
	with a draggable horizontal SWASplitter below it. A 'Data' collapse tab floats
	over the row's BOTTOM edge -- the edge facing the view, mirroring Source."
	self hasDataPanel ifFalse: [^ self].
	(dataRow notNil and: [dataRow owner notNil]) ifTrue: [^ self].
	self hideDataTab.
	dataRow := self newDataRow.
	flapHost ifNotNil: [:host |
		host showFlap: #data morph: dataRow.
		^ self layoutChanged].
	dataSplitter := SWASplitter horizontal
		resizeAction: [:delta | self growDataRowBy: delta];
		yourself.
	"Inserted before bodyRow, so the pane reads header / data / view top to bottom."
	self addMorph: dataSplitter inFrontOf: bodyRow.
	self addMorph: dataRow inFrontOf: dataSplitter.
	dataCollapseTab := self newFlapTabLabelled: 'Data' on: #collapseData balloon: 'Hide data source' edge: #top.
	self addMorphFront: dataCollapseTab.
	self layoutChanged
]

{
	#category : #'instance creation',
	#'squeak_changestamp' : 'MCPServer 8/3/2026 18:58'
}
SWAPane >> openInWindowLabeled: aString bounds: aRectangle [
	"Open me in a window that ALREADY has its final bounds. Morph>>openInWindowLabeled:
	guesses an extent from #fullBounds and adds the window to the world before the
	caller can correct it, so in XR SRPasteUpMorph>>addedMorph: has already built the
	SRMorphPanel around the guessed size. Sizing after that point leaves the panel's
	plane at the wrong aspect."

	| window |
	window := (SystemWindow labelled: aString) model: nil.
	window
		addMorph: self frame: (0 @ 0 extent: 1 @ 1);
		updatePaneColors;
		bounds: aRectangle.
	self enforceMinimumWindowWidth.
	"#addMorph:, not #openInWorld: the latter re-frames the window through
	RealEstateAgent and would throw away the bounds just set."
	self currentWorld addMorph: window.
	window beKeyWindow.
	self currentWorld startSteppingSubmorphsOf: window.
	^ window
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> openMarks [
	"Open the Marks flap: hide the vertical tab and slide the full Marks panel in at
	the LEFT of the body row, with a draggable SWASplitter between it and the view.
	No-op if already open. The panel's title acts as the collapse control (#collapseMarks)."
	(self isFlap: #marks showing: marksPanel) ifTrue: [^ self].
	flapHost ifNil: [self hideMarksTab].
	marksPanel := self newMarksPanel.
	flapHost
		ifNil: [
			marksSplitter := SWASplitter vertical
				resizeAction: [:delta | self growMarksPanelBy: delta];
				yourself.
			"Front-to-back: [marks panel | splitter | view]."
			bodyRow addMorphFront: marksSplitter.
			bodyRow addMorphFront: marksPanel]
		ifNotNil: [:host |
			marksCollapseTab ifNotNil: [:tab | tab delete].
			marksCollapseTab := nil.
			host showFlap: #marks morph: marksPanel].
	self updateMarksList.
	self layoutChanged
]

{
	#category : #'marks - persistence',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> openMarksBurgerMenu [
	"Pop up the Marks burger menu (Copy/Clear/Save/Load)."
	| menu |
	menu := MenuMorph new.
	self marksBurgerMenu: menu.
	self popUpMenu: menu
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 13:14'
}
SWAPane >> openMarksClassDiagram [
	"Open a live class diagram of the classes currently in the global mark set. It stays
	synced -- marking/unmarking classes anywhere updates it."
	^ SWAClassDiagram openOnMarks
]

{
	#category : #'pane menu',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> openPaneMenu [
	"Pop up the generic per-pane menu (the header-row hamburger)."
	| menu |
	menu := MenuMorph new.
	self paneMenu: menu.
	self popUpMenu: menu
]

{
	#category : #'source - flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> openSource [
	"Open the Source flap: hide the bottom tab and dock the source row at the BOTTOM of
	the pane, with a draggable horizontal SWASplitter above it (drag UP to grow). A
	'Source' collapse tab floats over the row's TOP edge (#collapseSource). No-op if
	already open. Loads the current selection's source, details and provenance."
	(self isFlap: #source showing: sourceRow) ifTrue: [^ self].
	flapHost ifNil: [self hideSourceTab].
	sourceRow ifNil: [sourceRow := self newSourceRow].
	flapHost
		ifNil: [
			sourceSplitter ifNil: [
				sourceSplitter := SWASplitter horizontal
					resizeAction: [:delta | self growSourceRowBy: delta negated];
					yourself].
			self addMorphBack: sourceSplitter.
			self addMorphBack: sourceRow.
			sourceCollapseTab := self newFlapTabLabelled: 'Source' on: #collapseSource balloon: 'Hide source' edge: #bottom.
			self addMorphFront: sourceCollapseTab]
		ifNotNil: [:host | host showFlap: #source morph: sourceRow].
	self updateSource.
	self updateDetails.
	self updateCoveringTests.
	self layoutChanged
]

{
	#category : #tally,
	#'squeak_changestamp' : 'MCPServer 8/5/2026 13:08'
}
SWAPane >> openTallyStopWindow [
	"Pop up a small window with a single STOP button that collects the live call tally.
	STOP -> #collectInvocationTally; closing without stopping -> #abandonInvocationTally.
	Retained so #collectInvocationTally can close it.

	THREE kinds of run share this window, and the wording is not decoration: what you
	are allowed to do while it is open differs. A tally decays as hot methods evict; a
	timing run does not and keeps the image slow; a TRACE evicts like the tally but
	KEEPS every call it did see, so its cost is memory that grows with what you do.
	The trace label says so, because 'exercise the system' is bad advice when the
	honest advice is 'do the one thing you want to look at'."
	| kind |
	liveTally ifNil: [^ self].
	kind := liveTally isTraceRun
		ifTrue: [#trace]
		ifFalse: [liveTally isTimingRun ifTrue: [#timing] ifFalse: [#tally]].
	tallyStopPanel := SWACoverageRunPanel new
		onStop: [self collectInvocationTally];
		onClose: [self abandonInvocationTally];
		openInWindowTitled: (kind == #trace
			ifTrue: ['Call Trace -- do the ONE thing, then Stop']
			ifFalse: [kind == #timing
				ifTrue: ['Call Timing -- exercise, then Stop']
				ifFalse: ['Call Tally -- exercise, then Stop']]);
		yourself.
	tallyStopPanel status:
		(kind == #trace
			ifTrue: ['Tracing ']
			ifFalse: [kind == #timing ifTrue: ['Timing '] ifFalse: ['Tallying ']]),
		liveTally methods size printString,
		' methods. Exercise the system, then press STOP to collect.',
		(kind == #trace
			ifTrue: [' (each method drops out after ',
				(liveTally evictAt ifNil: [0]) printString,
				' calls; the log itself is unbounded, so keep it short)']
			ifFalse: [kind == #timing
				ifTrue: [' (no eviction: the image stays slow until you do)']
				ifFalse: ['']])
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:21'
}
SWAPane >> packagesIndex [
	^ packagesIndex ifNil: [0]
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:22'
}
SWAPane >> packagesIndex: anIndex [
	"Row clicked. Selecting is the pane's business, navigating is the view's:
	#revealPackageNode: is a no-op unless the view has somewhere to go."
	| name node |
	packagesIndex := anIndex.
	self changed: #packagesIndex.
	anIndex = 0 ifTrue: [^ self].
	name := self packagesListItems at: anIndex ifAbsent: [^ self].
	node := (view respondsTo: #keyIndex)
		ifTrue: [view keyIndex at: name ifAbsent: [nil]]
		ifFalse: [nil].
	node ifNotNil: [view revealPackageNode: node]
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> packagesListItems [
	"The packages this map is actually showing. Empty for a view with no code root,
	which is what keeps the section collapsed for non-code views."
	| root |
	root := self codeRoot
		ifNil: [^ (SWACodeRootNode globsFrom: SWAPane codeMapWorkingSet)
			asSortedCollection asArray].
	^ root packageNames asSortedCollection asArray
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:06'
}
SWAPane >> packagesListMenu: aMenu [
	"Right-click menu for the Packages list. The working-set actions live here rather
	than on buttons: they change what EVERY new map opens on, not just this one."
	aMenu addTitle: (self packagesShowWorkingSet ifTrue: ['Working set'] ifFalse: ['Packages']).
	aMenu add: 'Add...' target: self selector: #addPackageHere.
	self selectedPackageName ifNotNil: [:n |
		aMenu add: 'Remove ', n target: self selector: #removePackageHere].
	aMenu addLine.
	aMenu add: 'Reset' target: self selector: #resetPackagesHere.
	aMenu add: 'Set as default working set' target: self selector: #savePackagesHere.
	^ aMenu
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> packagesShowWorkingSet [
	"True when this pane has no package set of its own and the list therefore shows the
	SHARED working set. Views other than the Code Map still rest on it -- the allocation
	tracer traces its classes, the trace instruments its methods -- so hiding it there
	hid the very thing that decided what was measured."
	^ self codeRoot isNil
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 10:47'
}
SWAPane >> padButton: aButton [
	| label |
	label := aButton firstSubmorph.
	aButton extent: label extent + (2 * self buttonPadding).
	label position: aButton center - (label extent // 2).
	^ aButton
]

{
	#category : #'pane menu',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:18'
}
SWAPane >> paneMenu: aMenu [
	"The generic per-pane overflow menu, opened from the hamburger icon at the FAR
	LEFT of the header row. This is the catch-all home for less-frequent / growing
	actions so they don't each need a button. Items may be gated on the view type:
	Export / Load are Code-Map-only (they read/write analysis JSON overlays)."
	aMenu addTitle: 'Pane'.
	(view isKindOf: SWACodeTreemapMorph) ifTrue: [
		aMenu add: 'Export...' target: self selector: #exportCoverage.
		aMenu add: 'Load...' target: self selector: #importData].
	self codeRoot ifNotNil: [:root |
		aMenu addLine.
		aMenu add: 'Add package...' target: self selector: #addPackageToCodeMap.
		aMenu add: 'Remove package...' target: self selector: #removePackageFromCodeMap.
		aMenu add: 'Set as default working set' target: self selector: #saveCodeMapWorkingSet.
		aMenu add: 'Reset to default working set' target: self selector: #resetCodeMapToWorkingSet].
	(view respondsTo: #datasets) ifTrue: [
		(view datasets select: [:each | each source respondsTo: #writeToFile:]) ifNotEmpty: [:saveable |
			aMenu addLine.
			saveable do: [:each |
				aMenu add: 'Save data: ', each name, '...' target: self selector: #saveDataset: argument: each]]].
	aMenu addLine.
	aMenu add: 'Remove all instrumentation wrappers'
		target: self selector: #cleanupAllWrappers.
	^ aMenu
]

{
	#category : #'cross-ref',
	#'squeak_changestamp' : 'MCPServer 7/14/2026 11:01'
}
SWAPane >> peerPanels [
	"Other open nav panels whose view is a cross-referenceable treemap."
	^ (SWAPane openPanels)
		select: [:p | p ~~ self and: [p treemap notNil]]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:56'
}
SWAPane >> popStructureOrNothing [
	"Back-button fallthrough when the current view has no zoom history of its own:
	revert the last structure morph (return to the tree we came from, e.g. the Code
	Map), keeping the window/chrome. If there is no structure history either, this is a
	no-op (Back at the very root does nothing)."
	(structureHistory notNil and: [structureHistory notEmpty]) ifFalse: [^ self].
	self restoreStructure: structureHistory removeLast
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 7/13/2026 18:38'
}
SWAPane >> popUpColorMenu [
	"Header 'Color' button: pop up the same Color menu the right-click context menu
	uses (shared #colorMenuMorph on the overlay)."
	self treemapOverlay ifNotNil: [:o | o popUpColorMenu]
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> popUpDataMenu [
	"Header 'Data' button: pop up the top-level Data menu (loaded datasets + open
	peers). Built by the PANEL so every tool -- not just the Code Map -- can pick a
	data source and cross-reference peers."
	| menu |
	menu := self dataMenuMorph.
	menu ifNil: [^ self treemapCoverageStatus: 'Data: load a dataset or open another treemap to cross-reference'].
	self popUpMenu: menu
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/1/2026 11:17'
}
SWAPane >> popUpDecorationMenu [
	"Header 'Links' button: pop up the same Links (decoration) menu the right-click
	context menu uses (shared #decorationMenuMorph on the overlay)."
	self treemapOverlay ifNotNil: [:o |
		(o respondsTo: #popUpDecorationMenu) ifTrue: [o popUpDecorationMenu]]
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> popUpMaskBaseMenu [
	"First step of building a mask (the 'Mask (B \ A)...' Data-menu entry): pop up the
	BASELINE A picker. Choosing A then pops the overlay B picker. Only meaningful with
	>=2 maskable datasets."
	| menu bases |
	bases := self maskableDatasets.
	bases size < 2 ifTrue: [
		^ self treemapCoverageStatus: 'Mask: need two call/coverage datasets to combine'].
	menu := MenuMorph new defaultTarget: self.
	menu addTitle: 'Baseline A (subtracted):  B \ A'.
	bases do: [:ds |
		menu add: (ds name ifNil: ['?'])
			target: self
			selector: #chooseMaskOverlayFor:
			argumentList: { ds }].
	self popUpMenu: menu
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:35'
}
SWAPane >> popUpMenu: aMenu [
	"Pop up aMenu inside this pane (see #dialogHost) at the hand position. THE way
	this tool opens a menu -- #popUpInWorld: must not appear anywhere in the SWA
	panes, see SWAPane class>>popUp:at:in:. Answers nil if aMenu is nil or empty, so
	callers may pass a menu builder's result straight through."
	^ self popUpMenu: aMenu at: self currentHand position
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:35'
}
SWAPane >> popUpMenu: aMenu at: aPoint [
	"Pop up aMenu inside this pane (see #dialogHost) at aPoint, in world coordinates."
	^ self class popUp: aMenu at: aPoint in: self dialogHost
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 17:20'
}
SWAPane >> popUpSizeMenu [
	"Header 'Size' button: pop up the same Size menu the right-click context menu
	uses (shared #sizeMenuMorph on the overlay). Always reachable, even on a
	collapsed/black canvas."
	self treemapOverlay ifNotNil: [:o | o popUpSizeMenu]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:36'
}
SWAPane >> popUpTreeMenu [
	"Header 'Tree' button: pop up the base-structure selector. If nothing else can
	be a structure yet, tell the user via the status line rather than nothing."
	| menu |
	menu := self treeMenuMorph.
	menu ifNil: [
		^ self treemapCoverageStatus:
			'Tree: load a space-tally node-tree JSON to switch structure'].
	self popUpMenu: menu
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:28'
}
SWAPane >> positionDataCollapseTab [
	"Pin the OPEN row's 'Data' collapse tab, centred on the BOTTOM edge of the data
	row, so it overlaps the row content."
	dataRow ifNil: [^ self].
	self positionFlapTab: dataCollapseTab onEdge: #bottom of: dataRow
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:28'
}
SWAPane >> positionDataTab [
	"Pin the collapsed 'Data' flap tab, centred on the TOP edge of the view."
	self positionFlapTab: dataTab onEdge: #top of: view
]

{
	#category : #'as yet unclassified',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:18'
}
SWAPane >> positionFlapTab: aTab onEdge: anEdge of: aReferenceMorph [
	"Pin the floating flap tab aTab to the given edge of aReferenceMorph, CENTRED along
	that edge, so it overlaps the content and steals no layout width/height. Forces the
	PANE's layout current first (#fullBounds on self): right after a pane is added or
	removed the pane's TableLayout hasn't repositioned the reference morph yet, so its
	bounds would be stale. No-op unless the tab is live."
	| b |
	(aTab isNil or: [aTab owner isNil]) ifTrue: [^ self].
	self fullBounds.
	b := aReferenceMorph bounds.
	anEdge caseOf: {
		[#left]   -> [aTab position: (b left @ (b center y - (aTab height // 2)))].
		[#right]  -> [aTab position: ((b right - aTab width) @ (b center y - (aTab height // 2)))].
		[#top]    -> [aTab position: ((b center x - (aTab width // 2)) @ b top)].
		[#bottom] -> [aTab position: ((b center x - (aTab width // 2)) @ (b bottom - aTab height))] }
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:30'
}
SWAPane >> positionMarksCollapseTab [
	"Pin the OPEN panel's Marks collapse tab, centred on the RIGHT edge of the panel --
	beside the splitter/slider, mirroring the divider side -- rather than on the left
	where it would cover the list rows. Delegates to #positionFlapTab:onEdge:of:."
	marksPanel ifNil: [^ self].
	self positionFlapTab: marksCollapseTab onEdge: #right of: marksPanel
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:18'
}
SWAPane >> positionMarksTab [
	"Pin the collapsed Marks floating tab, centred on the LEFT edge of the view.
	Delegates to the generic #positionFlapTab:onEdge:of:."
	self positionFlapTab: marksTab onEdge: #left of: view
]

{
	#category : #'source - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:24'
}
SWAPane >> positionSourceCollapseTab [
	"Pin the OPEN row's 'Source' collapse tab, centred on the TOP edge of the source
	row, so it overlaps the row content. Delegates to #positionFlapTab:onEdge:of:."
	sourceRow ifNil: [^ self].
	self positionFlapTab: sourceCollapseTab onEdge: #top of: sourceRow
]

{
	#category : #'source - flap',
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:24'
}
SWAPane >> positionSourceTab [
	"Pin the collapsed 'Source' flap tab, centred on the BOTTOM edge of the view.
	Delegates to the generic #positionFlapTab:onEdge:of:."
	self positionFlapTab: sourceTab onEdge: #bottom of: view
]

{
	#category : #'covering tests pane',
	#'squeak_changestamp' : 'MCPServer 6/25/2026 13:57'
}
SWAPane >> provenanceIndex [
	"List-model selection index for the covering-tests pane."
	^ provenanceIndex ifNil: [0]
]

{
	#category : #'covering tests pane',
	#'squeak_changestamp' : 'MCPServer 7/15/2026 11:08'
}
SWAPane >> provenanceIndex: anInteger [
	"List-model click handler for the side pane. The entry VALUE decides the action:
	 - nil (a '... N more' note) -> no-op;
	 - a topic id (SmallInteger) while a TOPIC dataset is active -> FOCUS that single
	   topic (weight-heat recolor) and show its top raw words in the Details box;
	 - a  fromKey -> partnerKey  Association (a CONTAINER's aggregated duplicate pair) ->
	   PREVIEW that pair's diff WITHOUT navigating, so the list stays and the clicked row
	   just highlights (keep #provenanceIndex);
	 - a plain String key -> the method-selection case: DIFF against the clicked partner
	   when a method is selected, else NAVIGATE (coverage / other provenance)."
	| assoc value |
	provenanceIndex := anInteger.
	(anInteger = 0 or: [provenanceEntries isNil]) ifTrue: [^ self].
	assoc := provenanceEntries at: anInteger ifAbsent: [^ self].
	value := assoc value.
	value ifNil: [^ self].   "non-navigating note"
	"Topic focus: entry value is a topic id while a topic dataset is active."
	((value isKindOf: Integer)
		and: [(view respondsTo: #isTopicProvenanceActive) and: [view isTopicProvenanceActive]]) ifTrue: [
			(view respondsTo: #focusTopic:) ifTrue: [view focusTopic: value].
			self refresh.
			^ self].
	"Container aggregated pair: preview the diff, keep the list + highlight."
	(value isKindOf: Association) ifTrue: [
		(view respondsTo: #previewDuplicatePairFrom:to:) ifTrue: [
			view previewDuplicatePairFrom: value key to: value value].
		^ self].
	"Method-selection case: diff if a method is selected, else navigate."
	((view respondsTo: #isDuplicationProvenanceActive) and: [view isDuplicationProvenanceActive]
		and: [view respondsTo: #dupDiffTarget:]
		and: [(view respondsTo: #selectionIsMethodForDiff) and: [view selectionIsMethodForDiff]]) ifTrue: [
			| node |
			node := (view respondsTo: #keyIndex)
				ifTrue: [view keyIndex at: value ifAbsent: [nil]]
				ifFalse: [nil].
			^ view dupDiffTarget: node].
	(view respondsTo: #selectNodeForKey:)
		ifTrue: [view selectNodeForKey: value]
]

{
	#category : #'covering tests pane',
	#'squeak_changestamp' : 'MCPServer 6/25/2026 13:57'
}
SWAPane >> provenanceList [
	"List-model contents for the covering-tests pane: the display labels of the
	current selection's provenance entries."
	^ (provenanceEntries ifNil: [#()]) collect: [:assoc | assoc key]
]

{
	#category : #context,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:34'
}
SWAPane >> rangeViewIcons [
	"DejaVu Sans Mono has these; the header font has none of them."
	^ Dictionary new
		at: #full put: (String with: (Character value: 16r25A3));
		at: #context put: (String with: (Character value: 16r25CE));
		at: #changes put: (String with: (Character value: 16r0394));
		at: #live put: (String with: (Character value: 16r25CF));
		yourself
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer (SqueakXR) 11/24/2026 16:22'
}
SWAPane >> rebuildCodeMap [
	"Re-tile this code map after its root's package set changed. Node building + layout
	can take seconds on a big package, so it runs under the same two-phase progress bar
	as the initial open (see SWACodeNode>>openTreemapLeafKind:). #setRoot: does the
	invalidation: drops the layout, flushes the marks cache, rebuilds the cross-ref key
	index -- marks are keyed by cross-ref key, so they survive as long as their node does."
	| tm root total done |
	tm := self treemap ifNil: [^ self].
	root := self codeRoot ifNil: [^ self].
	total := (root estimatedNodeCount max: 1) * 2.
	('Code map: ', root name) displayProgressFrom: 0 to: total during: [:bar |
		bar value: 'Building nodes + counting LOC...'.
		done := 0.
		SWAMethodInfoCache batchDuring: [
			root prewarmDo: [:n |
				done := done + 1.
				(done \\ 64 = 0) ifTrue: [bar value: done]]].
		tm setRoot: root.
		bar value: 'Laying out treemap...'.
		tm layoutProgress: [:n |
			done := done + 1.
			(done \\ 64 = 0) ifTrue: [bar value: (done min: total)]].
		tm ensureLayout.
		tm layoutProgress: nil.
		bar value: total].
	self updateCodeMapWindowLabel.
	self updatePackagesList.
	self refresh.
	tm changed
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> recordIntoEmptyTrace [
	| now trace |
	self canRecordTrace ifFalse: [^ self].
	now := Time utcMicrosecondClock.
	trace := SWATraceMorph on: (SWATraceNode new name: 'trace'; start: now stop: now; yourself).
	trace extent: view extent.
	self structureViews at: #liveTrace put: trace.
	self setStructureMode: #liveTrace.
	self openData.
	self startTraceRecording.
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> refresh [
	"Re-pull all label strings from the view and reload the source + details +
	covering-tests panes (if shown). The view calls this after any selection/zoom
	change, so it is also where linked panes hear about it."
	breadcrumbMorph ifNotNil: [breadcrumbMorph contents: self breadcrumbContents].
	selectionPathMorph ifNotNil: [selectionPathMorph contents: (self selectionPathContents ifNil: [''])].
	runInfoMorph ifNotNil: [runInfoMorph contents: (self runInfoContents ifNil: [''])].
	metaInfoMorph ifNotNil: [metaInfoMorph contents: (self selectionInfoContents ifNil: [''])].
	self updateSource.
	self updateDetails.
	self updateCoveringTests.
	self showSelectionInLeader.
	self notifyFollowers.
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 16:58'
}
SWAPane >> refreshDataPanel [
	"Reload every combo in the open data row from the view, for when the view changed
	the values itself."
	(dataRow isNil or: [dataRow owner isNil]) ifTrue: [^ self].
	dataRow allMorphsDo: [:m |
		(m isKindOf: SWAComboFieldMorph) ifTrue: [m refresh].
		(m isKindOf: UpdatingStringMorph) ifTrue: [m contents: m readFromTarget].
		(m valueOfProperty: #dataPanelRefresh) ifNotNil: [:selector | self perform: selector with: m]].
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> refreshMarksLists [

	marksList ifNotNil: [marksList changed].
	reviewedList ifNotNil: [reviewedList changed].
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:35'
}
SWAPane >> refreshMorphPanel [
	"Re-measure and repaint the SRMorphPanel showing this pane in XR; no-op elsewhere.
	See SWAPane class>>refreshMorphPanelFor:."
	self class refreshMorphPanelFor: self
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> releaseLiveRun [
	LiveRunPane == self ifFalse: [^ self].
	LiveRunPane := nil.
	self class refreshDataPanels.
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> removeFollower: aPane [
	followers ifNotNil: [followers remove: aPane ifAbsent: []].
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane >> removePackageFromCodeMap [
	"Pane menu: interactively drop a whole package from THIS live map. Refuses to empty
	the map -- a treemap of nothing is a bug report waiting to happen."
	| root shown choice |
	root := self codeRoot ifNil: [^ self].
	shown := root packageNames asSortedCollection asArray.
	shown size <= 1 ifTrue: [
		^ self treemapCoverageStatus: 'Packages: cannot remove the last package'].
	choice := UIManager default
		chooseFrom: shown values: shown
		title: 'Remove package from this code map'.
	choice ifNil: [^ self].
	root removePackages: choice.
	self renameCodeRootToItsPackages.
	self rebuildCodeMap
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> removePackageHere [
	^ self packagesShowWorkingSet
		ifTrue: [self removeSelectedPackageFromWorkingSet]
		ifFalse: [self removeSelectedPackage]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> removeSelectedMark [

	| picked |
	picked := (marksSelectedKeys notNil and: [marksSelectedKeys notEmpty])
		ifTrue: [marksSelectedKeys asArray]
		ifFalse: [commentEditKey ifNil: [#()] ifNotNil: [:key | {key}]].
	picked isEmpty ifTrue: [^ self].
	SWAMarkSet default removeAll: picked.
	SWAMarkSet reviewed removeAll: picked.
	marksSelectedKeys := Set new.
	marksPrimaryIndex := 0.
	reviewedPrimaryIndex := 0.
	commentEditKey := nil.
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:22'
}
SWAPane >> removeSelectedPackage [
	"[-] in the Packages list. Refuses to empty the map, same as
	#removePackageFromCodeMap -- a treemap of nothing is a bug report waiting to happen."
	| root name |
	root := self codeRoot ifNil: [^ self].
	name := self selectedPackageName ifNil: [
		^ self treemapCoverageStatus: 'Packages: select a package first'].
	root packageNames size <= 1 ifTrue: [
		^ self treemapCoverageStatus: 'Packages: cannot remove the last package'].
	root removePackages: name.
	packagesIndex := 0.
	self renameCodeRootToItsPackages.
	self rebuildCodeMap
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> removeSelectedPackageFromWorkingSet [
	"[-] on a pane with no package set of its own. Refuses to empty the working set --
	every tool that rests on it would then measure nothing."
	| name items |
	name := self selectedPackageName ifNil: [
		^ self treemapCoverageStatus: 'Working set: select a package first'].
	items := self packagesListItems asOrderedCollection.
	items size <= 1 ifTrue: [
		^ self treemapCoverageStatus: 'Working set: cannot remove the last package'].
	items remove: name ifAbsent: [].
	SWAPane codeMapWorkingSet: items.
	packagesIndex := 0.
	self updatePackagesList
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:39'
}
SWAPane >> removedMorph: aMorph [
	"Hook: a submorph left me -- a menu or dialog closing. Repaint the XR panel so
	the texture loses it too. See #addedMorph:."
	super removedMorph: aMorph.
	((aMorph isKindOf: MenuMorph) or: [aMorph isKindOf: DialogWindow])
		ifTrue: [self refreshMorphPanel]
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane >> renameCodeRootToItsPackages [
	"After an interactive add/remove the root's displayName still says whatever glob the
	map was opened on ('Raylib, SqueakXR'), which is now a lie. Rewrite it to the literal
	comma list of packages actually shown. That name is not just a label: mark provenance
	records it as 'scopeGlob' and SWAPane class>>spawnFromProvenance: re-opens the map
	from it, so it must stay a valid argument to #openOnPackageNamed:."
	| root |
	root := self codeRoot ifNil: [^ self].
	root name: (String streamContents: [:st |
		root packageNames asSortedCollection
			do: [:n | st nextPutAll: n]
			separatedBy: [st nextPutAll: ', ']])
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:35'
}
SWAPane >> request: aPromptString initialAnswer: aString [
	"Single-line text prompt that opens INSIDE this pane. Drop-in replacement for
	`UIManager default request:initialAnswer:`. Answers nil when cancelled (the
	UIManager version answers '' -- callers here already treat nil and empty alike)."
	^ self
		request: aPromptString
		initialAnswer: aString
		answerExtent: FillInTheBlankMorph defaultAnswerExtent
		acceptOnCR: true
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:35'
}
SWAPane >> request: aPromptString initialAnswer: aString answerExtent: anExtent acceptOnCR: aBoolean [
	"Build a FillInTheBlankMorph exactly the way FillInTheBlankMorph class>>request:...
	does, but run it modally as a CHILD of #dialogHost instead of in the world.
	Answers nil when cancelled.

	The whole reason this exists: every UIManager text prompt ends in
	DialogWindow>>getUserResponse, which used to hardcode `self openInWorld: world`.
	In XR that turns a prompt belonging to this tool into a separate SRMorphPanel
	floating in front of the user."
	| dialog |
	dialog := FillInTheBlankMorph new
		setQuery: aPromptString
		initialAnswer: aString
		answerExtent: anExtent
		acceptOnCR: aBoolean.
	dialog createAcceptButton action: [dialog textPane accept].
	dialog createCancelButton action: [dialog closeDialog: nil].
	^ dialog getUserResponseIn: self dialogHost
]

{
	#category : #dialogs,
	#'squeak_changestamp' : 'MCPServer 7/31/2026 16:35'
}
SWAPane >> requestMultiLine: aPromptString initialAnswer: aString answerHeight: aNumber [
	"Multi-line text prompt that opens INSIDE this pane. Drop-in replacement for
	`FillInTheBlank multiLineRequest:centerAt:initialAnswer:answerHeight:` -- note
	that no centerAt: is needed any more: the dialog is clamped into the pane."
	^ self
		request: aPromptString
		initialAnswer: aString
		answerExtent: FillInTheBlankMorph defaultAnswerExtent x @ aNumber
		acceptOnCR: false
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:47'
}
SWAPane >> resetCodeMapToWorkingSet [
	"Pane menu: throw away this map's ad-hoc package selection and go back to the stored
	working set. Useful after wandering into 'Kernel' to look at one thing."
	| root |
	root := self codeRoot ifNil: [^ self].
	root removePackages: '*'.
	root addPackages: SWAPane codeMapWorkingSet.
	root name: SWAPane codeMapWorkingSet.
	self rebuildCodeMap
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> resetPackagesHere [
	"Reset means 'back one level'. For a map with its own packages that is the stored
	working set; for the working set itself there is nowhere left to go but the
	shipped default."
	self packagesShowWorkingSet ifFalse: [^ self resetCodeMapToWorkingSet].
	SWAPane codeMapWorkingSet: SWAPane defaultCodeMapWorkingSet.
	packagesIndex := 0.
	self updatePackagesList.
	^ self treemapCoverageStatus:
		'Working set reset: ', SWAPane codeMapWorkingSet
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/27/2026 16:43'
}
SWAPane >> restoreFlapState: aDictionary [
	"The flaps are rebuilt for the current view, which need not support all of them."
	((aDictionary includesKey: #marks) and: [view respondsTo: #markedNodes])
		ifTrue: [self openMarks].
	(aDictionary includesKey: #data) ifTrue: [
		self openData.
		(aDictionary at: #data) ifNotNil: [:height |
			(dataRow notNil and: [dataRow owner notNil])
				ifTrue: [dataRow vResizing: #rigid; height: height]]].
	(aDictionary includesKey: #source) ifTrue: [
		self openSource.
		sourceRow height: (aDictionary at: #source).
		sourceMorph ifNotNil: [sourceMorph height: (aDictionary at: #source)]].
	self layoutChanged
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:56'
}
SWAPane >> restoreStructure: aKey [
	"Morph back to structure aKey WITHOUT recording history (the Back-button inverse of
	#setStructureMode:, which is the forward move that pushes history). Same in-place
	morph + relabel; no-op if already there or unresolvable."
	| newView |
	aKey == self activeStructureKey ifTrue: [^ self].
	(self structureViews includesKey: #intrinsic)
		ifFalse: [(view respondsTo: #datasets) ifTrue: [structureViews at: #intrinsic put: view]].
	newView := self viewForStructureKey: aKey.
	newView ifNil: [^ self].
	activeStructureKey := aKey.
	self morphViewInto: newView.
	self updateStructureWindowLabel
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:47'
}
SWAPane >> revealMarkInOpenView: aMarkKey [
	"If a view of aMarkKey's recorded kind+scope is ALREADY open, select the node there
	(like clicking it), so its source/details appear. Does NOT spawn a window -- silent
	no-op when no matching pane is open (use 'Show in a view' to force one). Prefers a
	matching pane but falls back to THIS pane if it happens to contain the node."
	| prov pane |
	aMarkKey ifNil: [^ self].
	prov := SWAMarkSet default provenanceAt: aMarkKey.
	pane := SWAPane paneMatchingProvenance: prov.
	pane ifNil: [
		((view respondsTo: #keyIndex) and: [view keyIndex includesKey: aMarkKey])
			ifTrue: [pane := self]].
	pane ifNil: [^ self].
	pane revealMarkKey: aMarkKey
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:45'
}
SWAPane >> revealMarkKey: aMarkKey [
	"Select the node identified by aMarkKey in this pane's view, as if the user had
	clicked it: the view finds the node by crossRefKey, selects it (zooming so the tile is
	visible) and refreshes the chrome, so the source/details appear. No-op if the view has
	no such node. (markKey == crossRefKey for classes and methods, which is where marks
	most often point.)"
	aMarkKey ifNil: [^ self].
	(view respondsTo: #selectNodeForKey:) ifTrue: [view selectNodeForKey: aMarkKey]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> reviewedListItems [

	^ SWAMarkSet reviewed keys asArray
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> reviewedListMenu: aMenu [

	| n |
	n := (self reviewedListItems select: [:each | marksSelectedKeys notNil and: [marksSelectedKeys includes: each]]) size.
	aMenu addTitle: 'Reviewed'.
	(commentEditKey notNil and: [SWAMarkSet reviewed includes: commentEditKey]) ifTrue: [
		aMenu add: 'Show in a view' target: self selector: #showSelectedMark.
		aMenu addLine].
	n > 0 ifTrue: [aMenu add: 'Remove selected (', n printString, ')' target: self selector: #removeSelectedMark].
	aMenu add: 'Copy reviewed (', SWAMarkSet reviewed size printString, ')' target: self selector: #copyReviewed.
	aMenu add: 'Clear reviewed' target: self selector: #clearReviewed.
	aMenu addLine.
	aMenu add: 'Save reviewed to file...' target: self selector: #saveReviewed.
	aMenu add: 'Load reviewed from file...' target: self selector: #loadReviewed.
	^ aMenu
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> reviewedListSelectionAt: anIndex [

	^ self isSelectedRow: anIndex in: self reviewedListItems
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> reviewedListSelectionAt: anIndex put: aBoolean [

	self selectRow: anIndex in: self reviewedListItems put: aBoolean.
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> reviewedPrimaryIndex [

	^ reviewedPrimaryIndex ifNil: [0]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> reviewedPrimaryIndex: anIndex shifted: shifted controlled: controlled [

	reviewedPrimaryIndex := self
		clickRow: anIndex
		in: self reviewedListItems
		shifted: shifted
		controlled: controlled
		from: self reviewedPrimaryIndex.
	marksPrimaryIndex := 0.
	self refreshMarksLists.
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 14:51'
}
SWAPane >> runInfoContents [
	"Line 1 of the info area: GENERIC, whole-run info (e.g. coverage status + the
	focused-subtree summary), independent of the current selection. Views opt in by
	implementing #runInfoString; otherwise we fall back to the legacy single
	#metaInfoString so non-split views keep working."
	(view respondsTo: #runInfoString) ifTrue: [^ view runInfoString ifNil: ['']].
	(view respondsTo: #metaInfoString) ifTrue: [^ view metaInfoString ifNil: ['']].
	^ ''
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 14:05'
}
SWAPane >> runSearch: aString [
	"Live name-filter driven by the header search field: dim every tile whose entity
	name doesn't contain aString (case-insensitive), keeping matches and their
	ancestors bright. Empty string clears the filter. Delegates to the view, which owns
	the match computation and redraw (see SWAView>>searchFor:)."
	view ifNil: [^ self].
	(view respondsTo: #searchFor:) ifTrue: [view searchFor: aString]
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:47'
}
SWAPane >> saveCodeMapWorkingSet [
	"Pane menu: make THIS map's package list the default the Apps-menu 'SWA Code Map'
	opens on (SWAPane class>>codeMapWorkingSet, also editable in the Preferences browser).
	Stores the concrete package names rather than any glob you typed, so what you see is
	exactly what comes back."
	| root |
	root := self codeRoot ifNil: [^ self].
	SWAPane codeMapWorkingSet: root packageNames asSortedCollection asArray.
	self treemapCoverageStatus:
		'Working set saved: ', SWAPane codeMapWorkingSet
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:18'
}
SWAPane >> saveDataset: aDataset [
	| path |
	path := self
		request: 'Write ', aDataset name, ' to:'
		initialAnswer: (FileDirectory default fullNameFor:
			((aDataset name select: [:each | each isAlphaNumeric or: ['-_.' includes: each]]), '.json')).
	(path isNil or: [path isEmpty]) ifTrue: [^ self].
	[aDataset source writeToFile: path withBlanksTrimmed]
		on: Error do: [:e | ^ self showMessage: 'Save failed: ', e messageText].
	self showMessage: aDataset name, ' written to ', path withBlanksTrimmed.
]

{
	#category : #'marks - persistence',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> saveMarks [
	"Prompt for a file name and write ALL marks + comments as JSON. Save always
	acts on the whole set (selection is a view concern, not persistence)."
	| name |
	name := UIManager default
		saveFilenameRequest: 'Save marks to file'
		initialAnswer: self defaultMarksFileName.
	(name isNil or: [name isEmpty]) ifTrue: [^ self].
	self class noteMarksFile: name.
	SWAMarkSet default saveToFile: name.
	self flashMarksMessage: 'Saved ', SWAMarkSet default keys size printString,
		' mark(s) to ', (FileDirectory localNameFor: name)
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> savePackagesHere [
	"'Default' only has work to do when this map has a package set of its own; the
	working set already IS the default."
	self packagesShowWorkingSet ifFalse: [^ self saveCodeMapWorkingSet].
	^ self treemapCoverageStatus:
		'This IS the working set: ', SWAPane codeMapWorkingSet
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:01'
}
SWAPane >> saveReviewed [
	"Prompt for a file name and write the whole reviewed set + comments as JSON."
	| name |
	name := UIManager default
		saveFilenameRequest: 'Save reviewed marks to file'
		initialAnswer: self defaultReviewedFileName.
	(name isNil or: [name isEmpty]) ifTrue: [^ self].
	self class noteMarksFile: name.
	SWAMarkSet reviewed saveToFile: name.
	self flashMarksMessage: 'Saved ', SWAMarkSet reviewed size printString,
		' reviewed mark(s) to ', (FileDirectory localNameFor: name)
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> selectRow: anIndex in: items put: aBoolean [

	| key |
	(anIndex between: 1 and: items size) ifFalse: [^ self].
	marksSelectedKeys ifNil: [marksSelectedKeys := Set new].
	key := items at: anIndex.
	aBoolean
		ifTrue: [marksSelectedKeys add: key. commentEditKey := key]
		ifFalse: [marksSelectedKeys remove: key ifAbsent: []].
	self updateCommentField.
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/16/2026 11:37'
}
SWAPane >> selectedMarkKeys [
	"The mark keys the Copy/Clear actions operate on: the multi-selection if any rows
	are selected, otherwise ALL marks. Returned in mark order (not selection order)."
	| all |
	all := SWAMarkSet default keys.
	(marksSelectedKeys isNil or: [marksSelectedKeys isEmpty]) ifTrue: [^ all asArray].
	^ all select: [:k | marksSelectedKeys includes: k]
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 15:22'
}
SWAPane >> selectedPackageName [
	^ self packagesListItems at: self packagesIndex ifAbsent: [nil]
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane >> selectedSourceContents [
	"Source text for the Show pane from the view, or nil if unsupported/none."
	^ (view respondsTo: #selectedSourceString)
		ifTrue: [view selectedSourceString]
		ifFalse: [nil]
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 14:51'
}
SWAPane >> selectionInfoContents [
	"Line 2 of the info area: info about the CURRENT SELECTION only (empty when
	nothing is selected). Views opt in by implementing #selectionInfoString; views
	that only support the legacy single-line #metaInfoString leave this line blank
	(their text already shows on line 1)."
	(view respondsTo: #selectionInfoString) ifTrue: [^ view selectionInfoString ifNil: ['']].
	^ ''
]

{
	#category : #content,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane >> selectionPathContents [
	"Selection-path string from the view, or nil if unsupported."
	^ (view respondsTo: #selectionPathString)
		ifTrue: [view selectionPathString]
		ifFalse: [nil]
]

{
	#category : #'code map - datasets',
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:55'
}
SWAPane >> setDataMode: aSymbol [
	"Data-menu action: make aSymbol the active data source on the wrapped view."
	| tm |
	tm := self treemap.
	(tm notNil and: [tm respondsTo: #setDataMode:]) ifTrue: [
		tm setDataMode: aSymbol.
		self refresh]
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:44'
}
SWAPane >> setDepth: aKind [
	(view respondsTo: #leafKind:) ifFalse: [^ Beeper beep].
	view leafKind: aKind.
	self updateDepthButtons.
	self refresh
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:55'
}
SWAPane >> setStructureMode: aKey [
	"Tree menu action: MORPH the panel's base view into the tree identified by aKey
	(#intrinsic = the Code Map; a dataset modeSymbol = that space tally's tree),
	reusing the SAME window/chrome. The other view is kept alive in structureViews
	so switching back is instant and lossless (the Code Map keeps its datasets, the
	tally keeps its layout). No-op if already active or unresolvable."
	| newView |
	aKey == self activeStructureKey ifTrue: [^ self].
	"Register the current intrinsic view before the first morph, so we can return."
	(self structureViews includesKey: #intrinsic)
		ifFalse: [(view respondsTo: #datasets) ifTrue: [structureViews at: #intrinsic put: view]].
	newView := self viewForStructureKey: aKey.
	newView ifNil: [^ self].
	"Remember where we came from so the Back button can revert this morph once the
	target view has no zoom history of its own left to unwind."
	structureHistory ifNil: [structureHistory := OrderedCollection new].
	structureHistory addLast: self activeStructureKey.
	activeStructureKey := aKey.
	self morphViewInto: newView.
	self updateStructureWindowLabel
]

{
	#category : #building,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:25'
}
SWAPane >> setView: aViewMorph [
	"Build the panel chrome around aViewMorph, top to bottom:
	  1. headerRow    -- wrapping button bar led by a generic pane hamburger menu
	                     (#buildHeaderRow),
	  2. crumbRow     -- breadcrumb line with the fullscreen toggle at its right
	                     (#buildCrumbRow),
	  3. info lines   -- selection PATH, RUN-info, SELECTION-info (#buildInfoLines),
	  4. bodyRow      -- the (initially hidden) left Marks panel + the view
	                     (#buildBodyRow).
	With a flapHost, 1-3 go to it as the #header flap instead.
	The source pane is created lazily by #toggleSource; the Marks panel by
	#toggleMarks. Each optional control is gated on the view/overlay SUPPORTING it
	(see #buildHeaderRow)."
	view := aViewMorph.
	self
		color: (Color gray: 0.15);
		layoutPolicy: TableLayout new;
		listDirection: #topToBottom;
		cellPositioning: #topLeft;
		hResizing: #spaceFill;
		vResizing: #spaceFill.
	self buildHeaderRow.
	self buildInfoLines.
	self buildCrumbRow.
	flapHost
		ifNil: [self chromeMorphs do: [:each | self addMorphBack: each]]
		ifNotNil: [:host | self handChromeTo: host].
	self addMorphBack: self buildBodyRow.
	(view respondsTo: #navPanel:) ifTrue: [view navPanel: self].
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 16:54'
}
SWAPane >> showDataTab [
	"Show the collapsed-state horizontal 'Data' flap tab, floating over the TOP edge
	of the view, centred. No-op if the row is open, the tab is already up, or the
	view has no data panel."
	flapHost ifNotNil: [^ self].
	self hasDataPanel ifFalse: [^ self].
	(dataRow notNil and: [dataRow owner notNil]) ifTrue: [^ self].
	(dataTab notNil and: [dataTab owner notNil]) ifTrue: [^ self].
	dataTab := self newFlapTabLabelled: 'Data' on: #openData balloon: 'Show data source' edge: #top.
	self addMorphFront: dataTab.
	self positionDataTab
]

{
	#category : #'marks - flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> showMarksTab [
	"The vertical Marks tab, floating over the LEFT edge of the view so it steals no width; placed by #positionMarksTab. On an XR container the flap is a panel of its own beside the pane, so the tab stays and toggles it."
	(view respondsTo: #markedNodes) ifFalse: [^ self].
	(flapHost isNil and: [marksPanel notNil and: [marksPanel owner notNil]]) ifTrue: [^ self].
	(marksTab notNil and: [marksTab owner notNil]) ifTrue: [^ self].
	marksTab := flapHost
		ifNil: [self newMarksTab]
		ifNotNil: [self newVerticalMarksTabOn: #toggleMarks balloon: 'Show or hide Marks'].
	self addMorphFront: marksTab.
	self positionMarksTab
]

{
	#category : #chrome,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:32'
}
SWAPane >> showMessage: aString [
	"Transient feedback in the run-info line. Not a dialog: a modal window would block
	the pane that triggered it."
	runInfoMorph ifNotNil: [runInfoMorph contents: aString]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:45'
}
SWAPane >> showSelectedMark [
	"Reveal the primary (last-clicked) mark in a real view via SWAPane>>showMarkKey:,
	which reuses an open pane of the recorded kind+scope or best-effort spawns one, then
	selects the node. Flashes a message if the mark has no usable provenance."
	commentEditKey ifNil: [^ self].
	(SWAPane showMarkKey: commentEditKey)
		ifNil: [self flashMarksMessage: 'No view to show this mark (missing scope).']
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> showSelectionInLeader [
	"Where this pane went its own way, the leader shows it as its red second selection."
	| key |
	(leaderPane isNil or: [followingNow == true]) ifTrue: [^ self].
	key := view selectedNode ifNotNil: [:node | node crossRefKey].
	key = (leaderPane view selectedNode ifNotNil: [:node | node crossRefKey]) ifTrue: [^ self].
	key = keyShownInLeader ifTrue: [^ self].
	keyShownInLeader := key.
	leaderPane view showForeignSelectionKey: key.
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:54'
}
SWAPane >> showSelectionPath: aStringOrNil [
	"Directly set the selection-path line (used for live hover feedback, which is
	not driven by the persistent selection)."
	selectionPathMorph ifNotNil: [selectionPathMorph contents: (aStringOrNil ifNil: [''])]
]

{
	#category : #'source - flap',
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> showSourceTab [
	"The horizontal Source tab, floating over the BOTTOM edge of the view; placed by #positionSourceTab. On an XR container the flap is a panel of its own below the pane, so the tab stays and toggles it."
	(flapHost isNil and: [sourceRow notNil and: [sourceRow owner notNil]]) ifTrue: [^ self].
	(sourceTab notNil and: [sourceTab owner notNil]) ifTrue: [^ self].
	sourceTab := flapHost
		ifNil: [self newFlapTabLabelled: 'Source' on: #openSource balloon: 'Show source' edge: #bottom]
		ifNotNil: [self newFlapTabLabelled: 'Source' on: #toggleSource balloon: 'Show or hide source' edge: #bottom].
	self addMorphFront: sourceTab.
	self positionSourceTab
]

{
	#category : #'flaps - host',
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 16:54'
}
SWAPane >> showsFullScreenButton [
	"In XR the Display is not what the user sees."
	flapHost ifNotNil: [^ false].
	^ (Smalltalk at: #SRWorld ifAbsent: [nil])
		ifNil: [true]
		ifNotNil: [:worldClass | worldClass current isNil]
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 16:56'
}
SWAPane >> showsMarks [
	^ self isFlap: #marks showing: marksPanel
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 16:56'
}
SWAPane >> showsSource [
	^ self isFlap: #source showing: sourceRow
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 16:08'
}
SWAPane >> showsTreeButton [
	"Show the Tree (base-structure) button whenever there is more than one structure
	to switch between -- which is simply what the menu would offer.

	This used to be hardcoded to 'is it a Code Map', which silently hid the button
	on every other tool: a Change Map or Git Map offering a Timeline and a Calendar
	had no way to reach them. Asking #structureOptions instead keeps the old
	behaviour for the Code Map (which always offers its alternates) and for the
	Space Tally (which offers nothing, so still no button), without naming classes.

	Also always true once we have morphed away from intrinsic, so there is
	guaranteed to be a way back even if the target view offers nothing itself."
	self activeStructureKey ~~ #intrinsic ifTrue: [^ true].
	^ self structureOptions size > 1
]

{
	#category : #source,
	#'squeak_changestamp' : 'jl-MCPServer 12/11/2026 15:20'
}
SWAPane >> sourceFoldEdges [
	"The splitters between details, source and covering tests, in Morph coordinates, nil where there is none: where an XR frame of the source row folds its outer panes."
	| parts splitterAt |
	sourceRow ifNil: [^ {nil. nil}].
	parts := sourceRow submorphs.
	splitterAt := [:index | (index between: 1 and: parts size) ifTrue: [
		(parts at: index) in: [:each | (each isKindOf: SWASplitter) ifTrue: [each center x]]]].
	^ {
		detailsPane ifNotNil: [:box | splitterAt value: (parts indexOf: box owner) + 1].
		coveringTestsColumn ifNotNil: [:column | splitterAt value: (parts indexOf: column) - 1]}
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane >> sourceMorph [
	"The embedded source pane, or nil if never shown. Owner is nil while hidden."
	^ sourceMorph
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> spawnFollower [
	"A second pane on the same tree, range and datasets that follows this one."
	| newView pane frame |
	view codeViewKey ifNil: [^ Beeper beep].
	newView := self newCodeView: view codeViewKey.
	newView extent: view extent.
	((view respondsTo: #leafKind) and: [newView respondsTo: #leafKind:])
		ifTrue: [newView leafKind: view leafKind].
	newView takeOverFrom: view.
	self wireOverlayFor: newView.
	pane := SWAPane on: newView.
	pane followPane: self.
	frame := (self enclosingWindow ifNil: [self]) bounds translateBy: 40 @ 40.
	pane openInWindowLabeled: '' bounds: frame.
	pane updateCodeViewWindowLabel.
	newView opensSourceFlap ifTrue: [pane openSource].
	^ pane
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> startInvocationTally: aCodeRoot [
	"Install live invocation-counting wrappers on the shown packages (Ingalls-style,
	self-evicting on hot methods). They stay installed while you exercise the system;
	a STOP window (see #openTallyStopWindow) collects them.

	CRITICAL: sweep any STRAY wrappers FIRST. If a prior run's wrappers are still
	installed (crash + snapshot restore, abandoned run, GC'd owner), installing on top
	LAYERS wrappers -- the new wrapper's originalMethod becomes the old wrapper, so
	collecting the new layer restores the OLD wrapper and strands it forever (this is
	the recurring Git-tool corruption). Starting from a clean slate makes each tally
	self-contained."
	liveTally ifNotNil: [^ self collectInvocationTally].
	self class liveRunPane ifNotNil: [:other | ^ self treemapCoverageStatus: 'Another Code Map has a live run: stop it first'].
	SWAMethodWrapper uninstallAllStrayWrappers.
	liveTally := SWACoverage new
		evictAt: 1000;
		captureCallTree: true;
		methodsForPackages: aCodeRoot packageNames.
	liveTally instrumentTally.
	self claimLiveRun.
	self treemapCoverageStatus: 'Tallying ', liveTally methods size printString,
		' methods -- exercise, then press STOP to collect'
]

{
	#category : #tally,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> startInvocationTiming: aCodeRoot [
	"Stopwatch twin of #startInvocationTally:: install live TIMING wrappers
	(SWATimingWrapper) on the shown packages, so every call is not only counted but
	bracketed with Time utcMicrosecondClock. They stay installed while you exercise
	the system; the STOP window collects them.

	Two differences from the counting tally, both deliberate and both costly:
	NO EVICTION -- a wrapper that drops out after 1000 calls would stop timing the
	very methods worth timing -- and real work on EVERY call instead of only the
	first thousand. So the image stays slower for the whole run. Keep the scope tight
	and the exercise short.

	Same CRITICAL stray sweep first as the counting twin: installing on top of a
	prior run's wrappers LAYERS them, and collecting the new layer then restores and
	strands the old one."
	liveTally ifNotNil: [^ self collectInvocationTally].
	self class liveRunPane ifNotNil: [:other | ^ self treemapCoverageStatus: 'Another Code Map has a live run: stop it first'].
	SWAMethodWrapper uninstallAllStrayWrappers.
	liveTally := SWACoverage new
		captureCallTree: true;
		methodsForPackages: aCodeRoot packageNames.
	liveTally instrumentTiming.
	self claimLiveRun.
	self treemapCoverageStatus: 'Timing ', liveTally methods size printString,
		' methods -- exercise, then press STOP to collect'
]

{
	#category : #tally,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> startInvocationTrace: aCodeRoot [
	"Event-log twin of #startInvocationTiming:: install live SWATraceWrappers on the
	shown packages, so every call is not only counted and timed but RECORDED, with its
	own start and end, in its own process's lane. They stay installed while you
	exercise the system; the STOP window collects them.

	The extra cost over timing is about 100 ns and 32 bytes PER CALL (measured on an
	empty method: 340 ns/call for timing, 440 for tracing). The bytes are bounded not
	by a buffer cap but by EVICTION -- each method drops out after evictAt calls -- so
	the worst case is evictAt x methods events, and the typical case is far less.
	Still: instrument a package, not the image.

	Same CRITICAL stray sweep first as both twins: installing on top of a prior run's
	wrappers LAYERS them, and collecting the new layer then restores and strands the
	old one."
	liveTally ifNotNil: [^ self collectInvocationTally].
	self class liveRunPane ifNotNil: [:other | ^ self treemapCoverageStatus: 'Another Code Map has a live run: stop it first'].
	SWAMethodWrapper uninstallAllStrayWrappers.
	liveTally := SWACoverage new
		captureCallTree: true;
		methodsForPackages: aCodeRoot packageNames.
	liveTally evictAt: 1000.
	liveTally instrumentTrace.
	self claimLiveRun.
	self treemapCoverageStatus: 'Tracing ', liveTally methods size printString,
		' methods -- exercise, then press STOP to collect'
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> startTraceRecording [
	"No STOP window: the Data flap's Stop collects."
	self class liveRunPane ifNotNil: [^ self].
	self canRecordTrace ifFalse: [^ self].
	tallyAsDataset := true.
	self startInvocationTrace: self codeMapView rootNode.
	self refreshDataPanel.
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 16:56'
}
SWAPane >> stopTraceRecording [
	| flaps result trace |
	liveTally ifNil: [^ self].
	flaps := self flapState.
	result := self collectInvocationTally.
	(result isKindOf: SWADataset) ifFalse: [^ self refreshDataPanel].
	trace := result structures detect: [:each | each key == #trace] ifNone: [^ self refreshDataPanel].
	self setStructureMode: (self structureKeyFor: result structure: trace).
	self restoreFlapState: flaps.
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:49'
}
SWAPane >> structureDatasets [
	"The dataset(s) whose tree(s) can BE a base structure -- restricted to the ACTIVE
	dataset only, so the Tree menu offers the transformations of the data you are
	currently looking at, not every retained dataset. Sourced from the intrinsic Code
	Map view, which owns the datasets regardless of which structure is displayed.
	Answers #() when the active dataset provides no structure (e.g. #none / a flat
	census)."
	| cm active |
	cm := self codeMapView.
	(cm notNil and: [cm respondsTo: #datasets]) ifFalse: [^ #()].
	active := (cm respondsTo: #activeDataset) ifTrue: [cm activeDataset] ifFalse: [nil].
	(active notNil and: [active providesStructure]) ifTrue: [^ { active }].
	^ #()
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:39'
}
SWAPane >> structureKeyFor: aDataset structure: aStructure [
	"A globally-unique Tree-menu key for one STRUCTURE of one dataset, namespaced by the
	dataset's modeSymbol so several datasets (each with several structures) share the
	Tree menu without collision. Symbol so it compares by identity like #intrinsic."
	^ (aDataset modeSymbol asString, '/', aStructure key asString) asSymbol
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 15:54'
}
SWAPane >> structureOptions [
	"{ key. label } pairs for the Tree selector: the intrinsic Code Map, plus one
	entry per retained structure-capable dataset (a space tally loaded from a node
	tree). Picking one MORPHS the view into that tree's tool in place."
	| opts base |
	opts := OrderedCollection new.
	base := self codeMapView.
	opts add: (Array with: #intrinsic with:
		(base ifNil: ['Code map'] ifNotNil: [:v | v structureLabel])).
	"ALTERNATE VIEWS of the same tree (timeline, calendar) -- offered by the base
	view itself rather than by a dataset, because the tree does not change; only the
	way it is drawn does."
	base ifNotNil: [
		base alternateStructures do: [:st |
			opts add: (Array with: (self alternateStructureKeyFor: st) with: st label)]].
	self structureDatasets do: [:ds |
		ds structures do: [:st |
			opts add: (Array
				with: (self structureKeyFor: ds structure: st)
				with: (ds name ifNil: ['?']), ' -- ', st label)]].
	^ opts asArray
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:22'
}
SWAPane >> structureViews [
	"Cache of fully-wired view morphs keyed by a structure symbol (#intrinsic for
	the map first opened here, or a dataset's modeSymbol for a structure dataset).
	Keeping the morphs alive is what lets Tree switch back and forth WITHOUT losing
	the Code Map's loaded datasets or the tally's layout."
	^ structureViews ifNil: [structureViews := Dictionary new]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/27/2026 16:43'
}
SWAPane >> switchToCodeView: aKey [
	"Morph between the views of code in place. All are kept, so going back finds the
	zoom and layout it left; the incoming one takes over the root, commit range,
	datasets and selection of the one it replaces, and the flaps that were open."
	| target flaps |
	(view codeViewKey isNil or: [aKey == view codeViewKey]) ifTrue: [^ self].
	self structureViews at: view codeViewKey put: view.
	target := self structureViews at: aKey ifAbsent: [self newCodeView: aKey].
	target extent: view extent.
	target takeOverFrom: view.
	flaps := self flapState.
	self morphViewInto: target.
	self wireOverlayFor: target.
	self restoreFlapState: flaps.
	self updateCodeViewWindowLabel.
	target opensSourceFlap ifTrue: [self openSource].
]

{
	#category : #'data flap',
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/22/2026 13:28'
}
SWAPane >> toggleData [
	"Toggle the Data flap open/collapsed."
	(dataRow notNil and: [dataRow owner notNil])
		ifTrue: [self collapseData]
		ifFalse: [self openData]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:09'
}
SWAPane >> toggleFocusMarked [

	(view respondsTo: #toggleFocusMarked) ifTrue: [view toggleFocusMarked].
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:39'
}
SWAPane >> toggleFollow [
	following := following ~~ true.
	followedState := nil.
	self updateFollowButton.
	following ifTrue: [self followLeader].
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/23/2026 12:21'
}
SWAPane >> toggleFullScreen [
	"Fullscreen toggle: cover the ENTIRE Display edge-to-edge, including the top
	docking/menu bar, or restore the previous frame. To hide the window's own title
	bar without touching its layout, we just push the window UP by its label height
	so the title bar sits above the visible Display and the panel fills the screen.
	The docking bar sits in the world's frontmost layer, so we insert the window at
	absolute submorph index 1 to draw over it; restoring re-adds it as a normal
	layered window. Unlike SystemWindow>>fullScreen this applies no insets."
	| window world top |
	window := self enclosingWindow ifNil: [^ Beeper beep].
	world := window world ifNil: [^ Beeper beep].
	savedWindowFrame
		ifNil: [
			savedWindowFrame := window bounds.
			world privateAddMorph: window atIndex: 1.
			"Offset up by the title-bar strip so it clips off the top of the Display."
			top := window labelHeight + window layoutInset + window borderWidth.
			window bounds: (Display boundingBox origin - (0 @ top)
				corner: Display boundingBox corner).
			fullButton ifNotNil: [fullButton labelGraphic: MenuIcons smallFullscreenOffIcon]]
		ifNotNil: [
			window bounds: savedWindowFrame.
			savedWindowFrame := nil.
			world addMorphFront: window.
			fullButton ifNotNil: [fullButton labelGraphic: MenuIcons smallFullscreenOnIcon]]
]

{
	#category : #marks,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> toggleMarks [
	"Toggle the Marks flap open/collapsed. Kept for any external/keyboard callers;
	the primary UI is now the vertical tab (#openMarks) and the panel-title collapse
	button (#collapseMarks)."
	(self isFlap: #marks showing: marksPanel)
		ifTrue: [self collapseMarks]
		ifFalse: [self openMarks]
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 12:41'
}
SWAPane >> toggleSource [
	"Toggle the Source flap open/collapsed. Kept for any external/keyboard callers; the
	primary UI is now the bottom 'Source' flap tab (#openSource) and the row-top
	collapse tab (#collapseSource)."
	(self isFlap: #source showing: sourceRow)
		ifTrue: [self collapseSource]
		ifFalse: [self openSource]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> toggleTraceRecording [
	self class liveRunPane
		ifNil: [self startTraceRecording]
		ifNotNil: [:pane | pane stopTraceRecording].
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> traceRecordingStatus [
	self class liveRunPane ifNotNil: [:pane |
		pane == self ifFalse: [^ 'Recording in another Code Map. Stop collects it there.'].
		self isRecordingTrace ifFalse: [^ 'A tally or timing run is live; Stop collects it.'].
		^ 'Recording ', liveTally methods size printString, ' methods. Do the one thing, then Stop.'].
	^ 'Record a new trace of ', (self codeMapView rootNode packageNames joinSeparatedBy: ', '), '.'
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 7/3/2026 11:23'
}
SWAPane >> treeMenuMorph [
	"Build the Tree menu: pick which node tree is the base structure. 'Code map'
	plus one entry per structure-capable dataset; the active one is ticked. Answers
	nil when there is nothing to switch to (no structure datasets loaded)."
	| opts menu current |
	opts := self structureOptions.
	opts size <= 1 ifTrue: [^ nil].
	current := self activeStructureKey.
	menu := MenuMorph new defaultTarget: self.
	opts do: [:pair | | key label |
		key := pair first.
		label := current == key ifTrue: ['* ', pair second] ifFalse: ['   ', pair second].
		menu add: label selector: #setStructureMode: argument: key].
	^ menu
]

{
	#category : #'cross-ref',
	#'squeak_changestamp' : 'MCPServer 6/23/2026 17:28'
}
SWAPane >> treemap [
	"The wrapped view, if it supports cross-referencing (treemap or flamegraph)."
	^ (view respondsTo: #keyIndex) ifTrue: [view] ifFalse: [nil]
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'MCPServer 6/24/2026 15:16'
}
SWAPane >> treemapCoverageStatus: aString [
	"Set the coverage status line on the code map (no-op if not a code map)."
	| tm |
	tm := self treemap.
	(tm respondsTo: #coverageStatus:) ifTrue: [tm coverageStatus: aString]
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 17:20'
}
SWAPane >> treemapOverlay [
	"The wrapped view's event/menu overlay, or nil if it has none."
	^ (view respondsTo: #overlayMorph) ifTrue: [view overlayMorph] ifFalse: [nil]
]

{
	#category : #'code map - working set',
	#'squeak_changestamp' : 'MCPServer 8/5/2026 17:46'
}
SWAPane >> updateCodeMapWindowLabel [
	"Re-derive the window title from the current root + render depth, matching the format
	SWACodeNode>>openTreemapLeafKind: uses at open time."
	| root tm win |
	root := self codeRoot ifNil: [^ self].
	tm := self treemap ifNil: [^ self].
	win := self enclosingWindow ifNil: [^ self].
	win setLabel: (tm leafKind
		ifNil: ['Code Treemap: ', root name, '  (LOC)']
		ifNotNil: [:k | 'Code Treemap: ', root name, '  (LOC, to ', k, ')'])
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 15:41'
}
SWAPane >> updateCodeViewWindowLabel [
	| window |
	window := self enclosingWindow ifNil: [^ self].
	view codeViewKey == #codeMap ifTrue: [^ self updateCodeMapWindowLabel].
	window setLabel: (view showsGitRange
		ifTrue: [view gitRangeLabel]
		ifFalse: [(self codeViewSpecs detect: [:each | each first == view codeViewKey]) second, ': ',
			(view rootNode ifNil: [''] ifNotNil: [:root | root name])])
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer 7/17/2026 12:41'
}
SWAPane >> updateCommentField [
	"Reload the comment editor and the read-only provenance details from the mark
	currently being edited."
	commentField ifNotNil: [commentField setText: self commentFieldText].
	marksDetailsMorph ifNotNil: [marksDetailsMorph setText: self marksDetailsText]
]

{
	#category : #context,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/27/2026 18:54'
}
SWAPane >> updateContextButtons [
	| toggle on |
	contextButtons ifNil: [^ self].
	toggle := contextButtons at: #toggle.
	on := view showsContext.
	toggle color: (on ifTrue: [self activeButtonColor] ifFalse: [Color gray: 0.3]).
	(contextButtons at: #tests) color: (view contextWithTests
		ifTrue: [self activeButtonColor]
		ifFalse: [Color gray: 0.3]).
	#(#tests #marks #recentre) do: [:key | | button |
		button := contextButtons at: key.
		(on or: [view shownContext notNil])
			ifTrue: [(button owner isNil and: [toggle owner notNil])
				ifTrue: [toggle owner addMorph: button after: toggle]]
			ifFalse: [button delete]]
]

{
	#category : #'covering tests pane',
	#'squeak_changestamp' : 'MCPServer 7/1/2026 14:32'
}
SWAPane >> updateCoveringTests [
	"If the covering-tests pane is showing, refill it from the view's current selection
	(tests covering the selected method, methods a test covers, or a container's
	aggregated duplicates) and update its title. PRESERVES the selected row when the
	list content is UNCHANGED -- so browsing a container's duplicate list (which
	previews a pair without changing the primary selection) keeps the clicked row
	highlighted instead of clearing it."
	| newEntries sameList |
	(sourceRow isNil or: [sourceRow owner isNil]) ifTrue: [^ self].
	coveringTestsPane ifNil: [^ self].
	newEntries := (view respondsTo: #provenanceListForSelection)
		ifTrue: [view provenanceListForSelection]
		ifFalse: [#()].
	sameList := provenanceEntries notNil
		and: [(provenanceEntries collect: [:a | a key]) = (newEntries collect: [:a | a key])].
	provenanceEntries := newEntries.
	sameList ifFalse: [provenanceIndex := 0].
	coveringTestsTitle ifNotNil: [
		coveringTestsTitle contents:
			((view respondsTo: #provenanceListTitle)
				ifTrue: [view provenanceListTitle]
				ifFalse: ['Coverage'])].
	coveringTestsPane updateList
]

{
	#category : #actions,
	#'squeak_changestamp' : 'jl-MCPServer 12/7/2026 11:31'
}
SWAPane >> updateDepthButtons [
	depthToggle ifNotNil: [:toggle | toggle changed].
]

{
	#category : #updating,
	#'squeak_changestamp' : 'MCPServer 6/29/2026 15:01'
}
SWAPane >> updateDetails [
	"If the Show-mode details box is showing, refill it from the current selection."
	(sourceRow isNil or: [sourceRow owner isNil]) ifTrue: [^ self].
	detailsPane ifNotNil: [
		detailsPane contents: (self detailInfoContents ifNil: [''])]
]

{
	#category : #following,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 16:38'
}
SWAPane >> updateFollowButton [
	followButton ifNil: [^ self].
	followButton color: (following == true
		ifTrue: [self activeButtonColor]
		ifFalse: [Color gray: 0.3]).
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> updateMarksList [

	| live |
	live := SWAMarkSet default keys asSet addAll: SWAMarkSet reviewed keys; yourself.
	marksSelectedKeys ifNotNil: [
		marksSelectedKeys := marksSelectedKeys select: [:k | live includes: k]].
	(commentEditKey notNil and: [(live includes: commentEditKey) not])
		ifTrue: [commentEditKey := nil].
	marksList ifNotNil: [marksList updateList].
	reviewedList ifNotNil: [reviewedList updateList].
	self updateMarksTitles.
	self updateCommentField.
]

{
	#category : #marks,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/26/2026 15:34'
}
SWAPane >> updateMarksTitles [

	marksTitleMorph ifNotNil: [
		marksTitleMorph contents: 'Marks (', SWAMarkSet default size printString, ')'].
	reviewedTitleMorph ifNotNil: [
		reviewedTitleMorph contents: 'Reviewed (', SWAMarkSet reviewed size printString, ')'].
]

{
	#category : #'marks panel',
	#'squeak_changestamp' : 'MCPServer 9/22/2026 16:05'
}
SWAPane >> updatePackagesList [
	"Refresh the Packages list and its count after the map's package set changed."
	| items |
	items := self packagesListItems.
	self packagesIndex > items size ifTrue: [packagesIndex := 0].
	packagesTitleMorph ifNotNil: [ | label |
		"Name which set this is: editing the working set changes what every other tool
		measures, editing a map's own packages changes only that map."
		label := self packagesShowWorkingSet ifTrue: ['Working set'] ifFalse: ['Packages'].
		packagesTitleMorph contents: (items isEmpty
			ifTrue: [label]
			ifFalse: [label, ' (', items size printString, ')'])].
	packagesList ifNotNil: [packagesList updateList]
]

{
	#category : #context,
	#'squeak_changestamp' : 'jl-MCPServer 12/4/2026 11:22'
}
SWAPane >> updateRangeViewToggle [
	rangeViewToggle ifNotNil: [:toggle | toggle changed].
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 6/25/2026 13:58'
}
SWAPane >> updateSource [
	"If the bottom area is showing, reload the source pane from the current selection."
	(sourceRow isNil or: [sourceRow owner isNil]) ifTrue: [^ self].
	sourceMorph ifNotNil: [
		sourceMorph setText: (self selectedSourceContents ifNil: [''])]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 15:55'
}
SWAPane >> updateStructureWindowLabel [
	"Reflect the active structure in the enclosing window title, if any."
	| win label |
	win := self enclosingWindow.
	win ifNil: [^ self].
	label := self activeStructureKey == #intrinsic
		ifTrue: [self codeMapView ifNil: ['Code Map'] ifNotNil: [:v | v structureLabel]]
		ifFalse: [self labelForStructureKey: self activeStructureKey].
	win setLabel: label
]

{
	#category : #coverage,
	#'squeak_changestamp' : 'jl-MCPServer 12/17/2026 17:04'
}
SWAPane >> updateTraceRecordButton: aButton [
	self class liveRunPane
		ifNil: [
			aButton label: 'Record'; color: (Color gray: 0.3).
			aButton setBalloonText: 'Instrument the packages of the Code Map and start a new trace']
		ifNotNil: [
			aButton label: 'Stop'; color: (Color r: 0.8 g: 0.1 b: 0.1).
			aButton setBalloonText: 'Collect the trace as a new dataset and show it in its Code Map'].
	self padButton: aButton.
]

{
	#category : #accessing,
	#'squeak_changestamp' : 'MCPServer 6/22/2026 16:50'
}
SWAPane >> view [
	"The wrapped view morph (treemap or flamegraph)."
	^ view
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer 8/4/2026 15:54'
}
SWAPane >> viewForStructureKey: aKey [
	"The (cached, fully-wired) view morph for a structure key. #intrinsic is the
	Code Map; a dataset modeSymbol builds -- once -- a Space Tally treemap on that
	dataset's retained structureRoot. Answers nil if the key can't be resolved."
	aKey == #intrinsic ifTrue: [^ self codeMapView].
	(aKey asString beginsWith: 'alt/') ifTrue: [^ self alternateViewForKey: aKey].
	^ self structureViews at: aKey ifAbsentPut: [
		| tm |
		tm := nil.
		self structureDatasets do: [:ds |
			ds structures do: [:st |
				(self structureKeyFor: ds structure: st) == aKey ifTrue: [
					tm := st buildViewExtent: view extent]]].
		tm ifNil: [^ nil].
		self wireOverlayFor: tm.
		tm]
]

{
	#category : #structure,
	#'squeak_changestamp' : 'MCPServer (MCPServer) 10/23/2026 13:41'
}
SWAPane >> wireOverlayFor: aTreemapMorph [
	"Attach the matching event/menu overlay to aTreemapMorph if it doesn't have one
	yet, mirroring the opener wiring (SWACodeNode>>openTreemapLeafKind: /
	SWASpaceTally>>openTreemap). The overlay class is the treemap's #overlayClass."
	| overlay |
	((aTreemapMorph respondsTo: #overlayMorph) and: [aTreemapMorph respondsTo: #overlayClass])
		ifFalse: [^ aTreemapMorph].
	aTreemapMorph overlayMorph ifNotNil: [^ aTreemapMorph].
	overlay := aTreemapMorph overlayClass new.
	overlay treemapMorph: aTreemapMorph.
	"bounds:, not extent:. A fresh Morph sits at 0@0, and #addMorph: KEEPS a
	submorph's own position -- so wiring an overlay onto a treemap that has already
	been placed in a window leaves the overlay hanging at the world origin, offset
	from the tiles it is supposed to cover by the treemap's own position. Every
	hover/click then hits the wrong tile (SWATreemapOverlay maps events with
	`evt position - self position`). The other openers get away with #extent:
	because they wire the overlay while the treemap is still at 0@0; this method
	is the one that may be handed an already-positioned view."
	overlay bounds: aTreemapMorph bounds.
	aTreemapMorph overlayMorph: overlay.
	aTreemapMorph addMorph: overlay.
	^ aTreemapMorph
]

{
	#category : #actions,
	#'squeak_changestamp' : 'MCPServer 7/21/2026 14:55'
}
SWAPane >> zoomOut [
	"Back button. Two-level unwind:
	 1. If the current view still has zoom history, zoom IT out (normal in-view Back).
	 2. Otherwise, if we morphed here from another structure (e.g. Code Map -> flamegraph
	    via the Tree menu), revert that morph -- returning to the setup we came from.
	This makes Back a complete way home even from a freshly-morphed flamegraph that has
	no zoom history of its own yet."
	((view respondsTo: #canZoomOut) and: [view canZoomOut])
		ifTrue: [view zoomOut. ^ self refresh].
	self popStructureOrNothing
]
