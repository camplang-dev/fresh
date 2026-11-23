# Test migration inventory
Every `@test` of the compiler modules, tagged by what it should become (TESTING.md section 9). Written in B9.T; **delete this file when no G, X, S or D row is left.**
| Tag | Meaning |
|---|---|
| K | keep as a unit test |
| G | becomes a language golden row |
| X | becomes a cross-module golden |
| S | becomes a scenario (`cli/`, `targets/` or `host/`) |
| D | duplicates existing coverage; remove it |
## Basis
- **camp-cli** was read test by test (the purpose line of each); its tags are reviewed.
- Every other module was tagged by a rule on the test body, so those tags are **candidates**, confirmed when the test moves:
  - testsuite and scenarios harness tests: K;
  - a body that embeds more than about 80 characters of Camp source in string literals and asserts a diagnostic, an output or an exit code: G;
  - the same with project references or build files in the body: X;
  - everything else: K.
- D is only found while moving (a fact another golden already covers); none is tagged yet.
| Tag | Tests |
|---|---|
| K | 364 |
| G | 74 |
| X | 22 |
| S | 68 |

## Moved
| Old test (camp-cli) | Now | Where its facts went |
|---|---|---|
| cliBuildKeepsReferencedProjectsApart | cli-03-01-referencedProjectsRebuild | reuse and rebuild steps and the interface of each module in the transcript; the unknown-identity round stays as the unit test `cliBuildNeverReusesWirOfAnUnknownCompiler` (it needs the stamp beside the test executable); the image member-name checks became `metadata camp` of each `.wir` |
| cliBuildBindsCompiledReferences | cli-03-02-compiledWirReferences | `-r` and `--reference`, hidden and implementing names refused, unbound, missing and corrupt references, `run` against a `.wir` (295) |
| cliDiagnosticsNameTheReferencedModule | cli-03-02-compiledWirReferences | the two `<interface of prod>` diagnostics |
| cliBuildNamesReferencedModules | cli-03-03-referencedInterfaces, cli-03-04-namelessReferencedProject | `--name` beats the name inferred from the first root source file; a nameless project builds to that name, declares it, and runs from its consumer (Q-57, steering 41) |
| cliBuildBindsReferencedInterfaces | cli-03-03-referencedInterfaces | struct, inline constant, string result, project with no function, shared static variable (316 and 85) |
| cliRunsProjectReferencesAsSeparateModules | cli-03-05-separateModulesRun | 188 |
| cliRunsADiamondOfModulesTheSameWhetherSourceOrWir | cli-03-05-separateModulesRun | 688 through source, `.wir` and mixed references |
| cliLibraryWithNamespacedMainsHasNoEntry | cli-03-06-staticLibraries | also the Q-51 (c) abstract-class library build |
| cliRefusesAModuleBuiltAgainstAnotherInterface | cli-03-07-staleInterfaceRefused |  |
| cliRunsAGenericClassOfAnotherModuleTheSameWhetherSourceOrWir | cli-03-08-providerTypesAcrossModules | 48 both ways |
| cliProviderHandsTheConsumerAnInterfaceClassADelegateAndAnOutFunction | cli-03-08-providerTypesAcrossModules | 35 both ways |
| cliBuildBindsReferencedLifetimes | cli-03-09-providerLifetimesAndAllocators |  |
| cliBuildBindsReferencedRetainedAllocator | cli-03-09-providerLifetimesAndAllocators |  |
| cliImplicitStandardLibraryOverride, cliImplicitStandardLibraryMissing, cliExplicitStandardLibraryReference, cliLibraryFlagsReachConsumers, cliLibraryFlagRedeclaration | cli-04-01-implicitStandardLibrary | the "beside the compiler" path is masked as `<compiler>` |
| cliRealStandardLibraryHelloWorld, cliRealStandardLibraryDefaultAllocatorClasses, cliStandardLibraryClassIsConstructedThroughTheCallersAllocator, cliOneCopyOfTheStandardLibraryServesEveryModule, cliInternalDeclarationsOfAnotherModuleDoNotCollide | cli-04-02-realStandardLibrary | `STDLIB home` installs the in-tree library |
| cliTestCommandRunsStandardLibraryClassesUnderTheTestAllocator, cliTestCommandRunsTheTestsOfAnExplicitLibrary | cli-04-03-testCommandWithStandardLibrary | leak sizes are masked |
| cliConfigurationFailuresAreReported | cli-05-01-configurationFailures |  |
| cliNaturalRangeOptions, cliRefusesATargetOutsideTheNaturalRange, cliRunsAProgramThatAssumesSpecifierWidths | targets-01-01-naturalWidthRange | the refusal steps assume an 8-byte host integer |

Still unit tests on purpose: `cliBuildNeverReusesWirOfAnUnknownCompiler` and `cliBuildRecordsProjectFlags` (image internals no command prints; K), `cliStandardLibraryImageKeepsEveryPlatform` (reads the WIR condition and type tables; K) and PC-2 `wirPortableImageLaysOutPerTarget` in camp-wir (no command prints a layout for another target: `waystone materialize --target` does not exist in `campc`; K).

## Inventory

### camp-build

`camp_build_model_tests.camp`

- K: buildStableBuildGraphIds
- K: buildNativeInputClassification
- K: buildRequestResponsePathRebasing
- K: buildRequestResponseCommentLines
- K: buildRequestImplicitStandardLibrary
- K: buildDocumentScanners
- K: buildArgumentValueBorrowing
- K: buildDirectiveSpans
- K: buildNaturalRangeOptions
- K: buildConditionalBuildArguments
- K: buildGraphFailureSpans
- K: buildRejectsLibraryFlagRedeclaration
- K: buildChecksFlagsOfAGraphWithSharedLibraries
- K: buildInvalidBuildInputs
- K: buildCancelledBuildGraph
- K: buildConditionalDirectiveSelection
- K: buildReferenceKindDiagnostics

`camp_configuration_tests.camp`

- K: buildConfigurationPrecedence
- K: buildCanonicalConfigurationGraphs
- K: buildConfigurationCollectionOrder
- K: buildInvalidConfigurationGraphs
- K: buildConfigurationEvaluation
- K: buildDeferredArgumentPredicates


### camp-cli

`camp_cli_command_surface_tests.camp`

- S: cliHelpListsCommands
- S: cliInitCreatesProject
- S: cliSourceFileIsNotBuildFile
- S: cliBadReferenceMessages
- S: cliTargetOptionRules

`camp_cli_compilation_tests.camp`

- S: cliSharedCompilationOptions
- S: cliBuildRunArtifactIdentity
- S: cliBuildRunGeneratorProject
- S: cliBuildRunAsyncProject
- S: cliRunMatchesServiceExecution
- S: cliNativeImportRouting
- S: cliFailedBuildPublication
- S: cliSemanticFailureLocation
- S: cliScalarProgramArgument
- S: cliRunWithoutMainFails
- S: cliBuildLibraryWithInterface
- S: cliStderrLogCallbacks
- S: cliLogLimitOption
- S: cliRunWirFile
- S: cliRunWirFileNativeImport
- S: cliRunAdHocProjectReference
- S: cliRunAdHocParentReference
- S: cliUnqualifiedNativeProvider
- S: cliAmbiguousAndMissingNativeProvider
- S: cliInactiveNativeImportIsNeverResolved
- G: cliConditionalSymbolSelectsOneName
- S: cliNativePointerResultReturnsToNativeUnchanged
- S: cliNativeStructResultArrivesByValue
- S: cliPortableImageRunsTheSameFromDiskAndMemory

`camp_cli_references_tests.camp`

- S: cliBuildNeverReusesWirOfAnUnknownCompiler
- S: cliBuildRecordsProjectFlags

`camp_cli_semantic_tests.camp`

- S: cliMetadataJsonGenerator
- S: cliSemanticCommandParity
- S: cliSemanticTargetSelection
- S: cliSemanticOwnerRelease
- S: cliMetadataCampSource
- S: cliMetadataReportsInvalidSource
- S: cliApiCompareSourceProjection

`camp_cli_sourcefile_tests.camp`

- K: cliSourcefileLexicalPaths
- K: cliSourcefileBelowRoot
- S: cliSourcefileDefaultAndRoot
- S: cliSourcefileAbsolutePaths
- S: cliSourcefileOutsideEveryRoot
- S: cliSourcefileBuildFileOptionsAndCollision

`camp_cli_standard_library_tests.camp`

- S: cliStandardLibraryImageKeepsEveryPlatform

`camp_cli_test_command_tests.camp`

- S: cliTestListSelectsByFilter
- S: cliTestListManifest
- S: cliTestRejectsResultFormat
- S: cliTestRunsEveryResultClass
- S: cliTestRunsSelectionAndIgnoredLeaks
- S: cliTestRunsExternalProject
- S: cliTestRunsLibraryAssert
- S: cliTestListsFactoryDeclarations
- S: cliTestRunsFactoryTests
- S: cliTestReportsFailedParentWithoutKeptChildren
- S: cliTestTrackingAllocatorFill
- S: cliTestWritesToArtifactDirectory
- S: cliTestWritesResultFiles

`camp_cli_tests.camp`

- S: cliNestedSourceDiscovery
- S: cliTransitiveModuleLoading
- S: cliBuildQueryParity
- S: cliBuildConditionalTokens
- S: cliInterpreterImportOptions
- S: cliTargetArgumentFlattening
- S: cliRecursiveTargetArguments
- S: cliProjectParseBudget
- S: cliSyntaxDiagnosticParity
- S: cliRequestedDiagnostics
- S: cliLowBudgetFailure
- S: cliModuleParseBudget
- S: cliTargetBuiltInFacts


### camp-core

`camp_cancellation_tests.camp`

- K: coreCancellationIsMonotonic

`camp_core_tests.camp`

- K: coreIdAndLocationWidths
- K: coreStatusValues

`camp_name_table_tests.camp`

- K: nameTableInternsOnce
- K: nameTableGrowsAndKeepsViews
- K: nameTableStoresLongNames

`camp_table_tests.camp`

- K: tableAppendGrowsAndKeepsEntries
- K: tableAtOutsideCountIsNull
- K: tableReserveRefusesPastTheCeiling
- K: tableRangeBorrowsEntries
- K: tableExtendFillsTheGap


### camp-expansion

`camp_abi_expansion_tests.camp`

- G: expansionOriginViews
- G: expansionIteratorNativeIdentities
- G: expansionIteratorSymbolOverride
- G: expansionIteratorPredeclaredStates
- G: expansionOverloadDeterminismModel
- G: expansionArrayCarrierModel


### camp-lowering

`camp_dispatch_lowering_tests.camp`

- G: loweringDispatchModel

`camp_lowering_failure_tests.camp`

- G: loweringCollectsIndependentBodyFailures

`camp_lowering_model_tests.camp`

- K: loweringAdjacentDirectCalls
- K: loweringCompleteSchema
- K: loweringInvalidRecords
- K: loweringModelFailure
- K: loweringCanonicalSnapshots
- K: loweringBlockContinuationOrdersInstructions

`camp_scalar_lowering_tests.camp`

- K: loweringStaticBodyDemand
- K: loweringReachableBodyDemand
- K: loweringParameterOriginsAndCfg
- K: loweringWideValueCopyModel
- G: loweringUnsupportedStatementDiagnosticModel
- K: loweringNativeWidthRepresentationModel
- K: loweringPointerRepresentationIdentity
- K: loweringErasedGenericCallModel
- K: loweringGenericSizeCapabilityModel
- K: loweringGenericTypeNameCapabilityModel
- K: loweringGenericInterfaceCapabilityModel
- K: loweringArrayOptionalStorageModel
- K: loweringAggregateCapacityFailure
- K: loweringLocalCapacityFailure
- K: loweringCharacterWidthModel
- K: loweringFixedIntWidthModel
- K: loweringStringCarrierModel
- K: loweringArrayDirectCallModel
- K: loweringNestedPointerBoundaryModel
- K: loweringForwardedResultSlotModel
- K: loweringArrayExternCallModel
- K: loweringFoldsConstantExpressions
- K: loweringKeepsTargetSizesBound
- K: loweringScalarLogIntrinsicModel
- K: loweringStringLogIntrinsicModel
- K: loweringUnsignedLiteralCoercionModel
- K: loweringFloatCarrierEncodingModel
- K: loweringLogExternCoexistenceModel
- K: loweringArrayRangeViewModel
- K: staticFieldLowersToGlobalStorage
- K: staticInitialValueLowersToResidualSteps
- K: lateFixedArrayLengthLowersToResidualStorage
- K: loweringArrayInitializationFill
- K: loweringAtomicIntrinsicModel


### camp-metadata

`camp_metadata_camp_printer_tests.camp`

- K: metadataCampSourceOrderAndSpacing
- G: metadataCampSourceSpellsTypesAndConditions
- K: metadataCampSourceSpellsLateFixedLengths
- K: metadataCampSourceSpellsSpecifierAliases
- K: metadataCampSourceMarksLateLengthApart
- K: metadataCampSourceSpellsLifetimes
- K: metadataCampSourceSpellsGenericReceiver
- G: metadataCampSourceSpellsAsyncCallableTypes
- K: metadataCampSourceSpellsRetainedAllocator
- G: metadataCampSourceIsIdempotent
- K: metadataCampSourceBounds
- K: metadataCampSourceNamespaceBlocks
- K: metadataCampSourcePrintsWrittenShapes
- K: metadataConformanceToProjection
- K: metadataConformanceIgnoresRowNumbering
- K: metadataParameterAttributesBelongToTheParameter

`camp_metadata_erased_projection_tests.camp`

- G: metadataErasedViewerShapes
- K: metadataRecordsProjectFlags

`camp_metadata_product_tests.camp`

- K: metadataStableKeyDifferences
- K: metadataConformancePolicy
- K: metadataKeyChanges
- K: metadataDeterministicMetadataJson
- K: metadataGenericMetadataJson
- K: metadataUnknownMetadataPreservation

`camp_metadata_roundtrip_tests.camp`

- K: metadataVocabularyValues
- K: metadataLogicalDeclarationKeys
- K: metadataExpansionContractRoundTrip
- K: metadataInterfaceAvailabilityRows
- K: metadataCompleteMetadataLookup
- K: metadataRoleRoundTrip
- K: metadataTargetAlternatives
- K: metadataInvalidMetadataImages

`camp_metadata_source_model_tests.camp`

- G: metadataDecodedSourceModelParity
- K: metadataRecordsTheNaturalRange
- K: metadataAvailabilityProjection
- K: metadataExtensionMetadataProjection
- G: metadataAsyncSurfaceProjection
- K: metadataConstantValues
- K: metadataInlineMemberIsOnlyAConstant
- K: metadataConformanceComparesRelationshipConditions
- K: metadataConstructorNamedAfterOwner
- K: metadataConformanceComparesValues
- K: metadataFoldedDefaultsAndArguments


### camp-packages

`camp_package_tests.camp`

- G: packagesExtensionMemberLookup
- K: packagesLoadSideEffects
- K: packagesCampAddressableExpansions
- K: packagesCompiledInterfaceCollisions
- G: packagesSourceMetadataParity
- K: packagesLockMismatches


### camp-scenarios

`camp_scenarios_harness_tests.camp`

- K: scenariosWordsAndNames
- K: scenariosRejectUnknownCommands

`camp_scenarios_parent_tests.camp`

- K: scenariosCli03References
- K: scenariosCli04StandardLibrary
- K: scenariosCli05BuildFiles


### camp-semantics

`camp_api_semantics_tests.camp`

- K: semanticsCheckedThrowsAcceptPropagationForms
- G: semanticsApiValidationRejectsExportedStdType

`camp_availability_semantics_tests.camp`

- G: semanticsAvailabilityProofMatrix

`camp_body_semantics_tests.camp`

- G: semanticsBodiesRequireExplicitCallsForPrepExtensionAccessors
- G: semanticsBodyDiagnosticsUseTheExactOffendingSourceSpans
- G: semanticsAwaitSitesAreNumberedInCompletionOrder
- G: semanticsBodiesRejectInvalidExpressionStatementFlowAndLifetimeForms
- G: semanticsBodiesRejectCarrierOperationsAndMismatchedStorage
- G: semanticsCharacterLiteralsRejectMalformedAndNonFittingCases
- G: semanticsStringLiteralsRejectMalformedAndNonFittingCases
- G: semanticsResolvedCoreOperations
- G: semanticsBodiesRejectBoundExtensionReferencesWithoutReceiverCallableContext
- G: semanticsArrayMemberTypeModel
- G: semanticsGenericPointerSubstitutionIdentity
- G: semanticsExecutableDemandModel
- G: semanticsBodiesBindLongChainsOfEachShape
- G: semanticsFlowChecksFindEachNameOfALargeBody
- G: semanticsBodyDependenciesFollowConstructedAndReadTypes

`camp_constant_semantics_tests.camp`

- K: semanticsConstantBindingModel
- K: staticFieldInitializersStayFieldStorage
- G: semanticsConstantFoldsEveryValueKind
- K: semanticsConstantChecksResidualsAgainstEveryLayout
- K: semanticsConstantChecksNaturalIntegersAgainstTheRangeMinimum
- K: semanticsConstantChecksSpecifiedNaturalIntegersAgainstTheSpecifierWidths
- G: semanticsConstantOverTargetFactStaysResidual
- G: semanticsStaticInitialValueKeepsItsResidualProgram
- G: semanticsLateFixedArrayLengthKeepsItsResidualProgram
- K: semanticsResidualProgramTypesFollowTheOperands
- K: semanticsConstantLookupsFindEachConstantOfALongChain

`camp_intrinsic_atomic_semantics_tests.camp`

- G: semanticsIntrinsicAtomicAcceptsTheSixApprovedOverloads
- G: semanticsIntrinsicAtomicMisspelledIdentityIsOrdinary
- G: semanticsIntrinsicAtomicDiagnosesEveryMalformedShape
- K: semanticsIntrinsicAtomicNonCallableDeclarationIsReported

`camp_intrinsic_log_semantics_tests.camp`

- K: semanticsExplicitUtf8LogPointerShape
- K: semanticsExplicitHexLogPointerShape
- G: semanticsIntrinsicLogDiagnosesEveryMalformedCaseOnAMatchingIdentity

`camp_signature_semantics_tests.camp`

- G: semanticsSignatureOwners
- G: semanticsSignaturesRejectInvalidExtensionDeclarationForms
- G: semanticsSignatureValidationRejectsMisleadingPropertiesAndMalformedFamilies
- G: semanticsSignaturesSeparateErasedTransportFromCopyAndSizeCapabilities
- G: semanticsSignaturesValidateIndexAndRangeParameterContracts
- G: semanticsErasedTypesAreRejectedFromByValuePositionsButAllowedAsStackLocals
- K: semanticsFrozenTargetConversionModel
- G: semanticsLongAttributeArgument
- K: semanticsSymbolArmsKeepTargetFactsAndDecideFlags

`camp_spec_semantics_tests.camp`

- K: semanticsKnownButUnprovenSpecifiers
- K: semanticsDefaultSpecifiersAreOmissionForIdentity
- K: semanticsSpecifierAliasSelection
- K: semanticsExplicitTargetCallInsistsOnTheDefault
- K: semanticsOmittedCallSpecInheritsContractConvention
- K: semanticsTypeSpecOnNaturalIntegers
- K: semanticsTypeSpecWidthRanges
- K: semanticsLongRequirementsAreReported

`camp_type_semantics_tests.camp`

- G: semanticsRejectsUnrecognizedGenericConstraintSpelling
- K: semanticsSourceBindingReportsTheExactInvalidDeclarationLocation
- K: semanticsNominalTypeIdentity
- K: semanticsCanonicalTypeIdentity
- K: semanticsDeclaredFactAliasSelection
- K: semanticsTargetFactAliasChainIsOneBoundInteger
- K: semanticsConditionalAliasAndFieldLayoutMatrix
- K: semanticsDeclaredCarrierCompatibilityModel
- K: semanticsIntegerCarrierIdentityAndLayout
- K: semanticsNaturalRangeConversions


### camp-service

`camp_conditional_service_tests.camp`

- K: serviceTargetProjection

`camp_diagnostics_tests.camp`

- K: serviceDiagnosticSetOperations
- K: serviceWirVerificationFailureNamesTheFunction
- K: serviceWorkspaceParseQueries
- K: serviceBuildCycleDiagnostics
- K: serviceCancelledWorkspaceSnapshot
- K: diagnosticCatalogIsComplete

`camp_factory_storage_tests.camp`

- X: serviceFactoryFilterSelectsLongNameChild
- X: serviceFactoryNamesGrowAndRemainOwned
- X: serviceFactoryOutParameterIsRejected
- X: serviceTestBuildParsesAndBindsOnce

`camp_service_analysis_tests.camp`

- K: serviceAnalyzeProjectCleanSource
- K: serviceAnalyzeProjectKeepsAnalysisWithBodyErrors
- K: serviceAnalyzeProjectReportsDeclarationErrorsWithoutAnalysis
- K: serviceProjectAnalysisSymbolAt
- K: serviceProjectAnalysisSummary
- K: serviceProjectAnalysisDocumentSymbols
- K: serviceProjectAnalysisReferencesAndWorkspaceSymbols

`camp_service_build_fingerprint_tests.camp`

- K: serviceBuildFingerprintCoversInputs
- K: serviceBuildFingerprintCoversCompilerCommit

`camp_service_compilation_tests.camp`

- K: serviceBuildRequestTransientRoot
- K: serviceBuildRequestBackslashPaths
- K: serviceBuildRequestMissingSource
- X: serviceReportsIndependentExtensionDeclarationErrors
- K: serviceReportsInvalidLoggingIntrinsicDeclaration
- X: serviceRejectsLoweringDemandBeyondRequestedLimit
- K: serviceAppliesTheNaturalWidthRange
- X: serviceSuppressesCascadesFromInvalidExtensionMethods
- K: serviceBuildRequestTokenEquivalence
- K: serviceBuildRequestUnsupportedToken
- K: serviceBuildRequestConfiguredQuotedPath
- K: serviceBuildRequestNestedResponse
- K: serviceBuildRequestTargetResponses
- K: serviceBuildRequestRootTarget
- K: serviceBuildRequestReferencedProject
- X: serviceReferencedLibraryUncalledExtern
- K: serviceBuildRequestResponseFailures
- K: serviceBuildRequestIncludeProvenance
- K: serviceClosedProjectCompilation
- K: serviceGenericRepresentationErasureModel
- K: serviceErasedArrayIndexModel
- K: serviceLambdaOriginsMapToSource
- K: servicePersistedGenericCapabilityModel
- X: serviceDefaultAbiExtern
- X: serviceConsoleAbiWrapper
- K: serviceSessionOwnerLifetime
- K: serviceExecutionEventsAndCancellation
- K: serviceResumeBudgetFrames
- K: serviceTrappedExecutionSession
- K: serviceDeterministicCompilation
- K: serviceConditionalPortablePackage
- K: serviceOutputIndependentOfTargetSizeof
- K: serviceOutputIndependentOfTargetNintField
- K: serviceOutputIndependentOfTargetGuardedField
- K: serviceOutputIndependentOfTargetPointerCast
- K: serviceOutputIndependentOfTargetFixedArray
- K: serviceOutputIndependentOfTargetGuardedFunction
- K: serviceOutputIndependentOfTargetGuardedGlobal
- K: serviceOutputIndependentOfTargetSizeofFold
- K: serviceOutputIndependentOfTargetResidualConditional
- K: serviceOutputIndependentOfTargetConfiguredValue
- K: serviceOutputIndependentOfTargetInt64Arithmetic
- K: serviceOutputIndependentOfTargetExportedConstant
- K: serviceOutputIndependentOfTargetExportedConditionalConstant
- K: serviceOutputIndependentOfTargetExportedStructSizeConstant
- K: serviceOutputIndependentOfTargetGuardedConstants
- K: serviceOutputIndependentOfTargetNintShift
- K: serviceOutputIndependentOfTargetStructSizeof
- K: serviceOutputIndependentOfTargetConfiguredStatement
- X: serviceNativeCallInNestedConfiguredArmIsNotBoundOnTheHost
- X: serviceInlineConstantOverTargetFactAgreesWithTheHostAtRun
- X: serviceNativeSymbolChosenByTargetFactIsPickedAtRun
- K: serviceOutputIndependentOfTargetTypeSpecPointer
- K: serviceOutputIndependentOfTargetBoundIntegerAlias
- K: serviceOutputIndependentOfTargetBoundIntegerArithmetic
- K: serviceOutputIndependentOfTargetLibraryTimeChain
- G: serviceReportsBoundIntegerDiagnostics
- G: serviceReportsSpecifierAliasesOnTargetFacts
- K: serviceBindsEachBodyOnce
- K: serviceLowersOnceWithFalseRequirements
- K: serviceAggregateLifecycleModel
- K: serviceCompilationFailureKindsModel
- X: serviceCallArgumentLimitDiagnosticModel
- K: serviceRecursiveGenericErasureModel
- K: serviceCancelledCompilation
- X: serviceTransactionalRuntimeLoading
- X: serviceLogSink
- K: serviceScalarMainArgumentContract
- K: serviceNamespacedMainIsSelectedAndRun
- G: serviceAmbiguousNamespacedMainIsLocated
- K: serviceArrayInitializationEvaluatesItemsInOrder
- X: serviceDiscoversRootTests
- X: serviceDiscoversFactoryTests
- X: serviceWithinDeclaredBeforeThrownArgumentOrder
- X: serviceRunsFactoryTestChildren
- X: serviceRunsTestsWithDistinctOutcomes
- K: serviceCompilesAgainstACompiledModule

`camp_service_position_tests.camp`

- K: serviceSourceLineIndexMapsOffsetsAndPositions
- K: serviceSourceLineIndexHandlesEmptyAndUnterminatedText
- K: serviceSyntaxNodeAtFindsTheInnermostNodeAndToken

`camp_service_tests.camp`

- K: serviceLambdaSymbolHidden
- K: serviceAsyncCompletionHidden
- K: serviceAsyncFrameHidden
- K: serviceAsyncThrownIsCompletionArgument
- K: serviceMetadataQueries
- K: serviceExpansionMetadata
- K: serviceIteratorMetadata
- G: serviceEscapedAndThrownMetadata
- G: serviceIncrementalExpansionRecords
- K: serviceProfiles
- K: serviceSnapshotTargetCatalog
- K: serviceAnalyzesWithoutSelectedTarget
- K: serviceExtensionFactResolution
- K: serviceWorkspacePublication
- K: serviceReleaseOrders
- K: serviceFinalizerCleanup
- K: serviceAllocationFailure
- K: serviceMemoryBudget
- K: serviceInvalidSourceSnapshot
- K: serviceWorkspaceLifetimeStress
- K: serviceMetadataCampSource
- K: serviceMetadataCampSourceLayoutTypes
- K: serviceMetadataOfAClassTypeNameDefault
- K: serviceInterfaceFingerprintCoversWhatAConsumerReads
- K: serviceConformanceOfPrintedDeclarations

`shared_consumer_tests.camp`

- K: sharedServiceTransientRequest
- X: sharedServiceLogsAndDiagnostics


### camp-symbols

`camp_symbol_index_tests.camp`

- G: symbolsRejectDisjointGuardedDuplicates
- G: symbolsCollideAcrossModulesOnlyWhenBothAreVisible
- K: symbolsReportInvalidOutOfScopeMembers
- K: symbolsNamespaceShardCreation
- K: symbolsSourceAndNativeIdentity
- G: symbolsDeclarationCategories
- K: symbolsLogicalPathStableIds
- K: symbolsConstructorNameSkipsVisibilityWord


### camp-syntax

`camp_conditional_projection_tests.camp`

- K: syntaxCanonicalRequirements
- K: syntaxConfiguredConditionalArms

`camp_lexer_checkpoint_tests.camp`

- K: syntaxLexerCheckpointReuse
- K: syntaxLexerCompactTables

`camp_lexer_tests.camp`

- K: syntaxCancelledLexing

`camp_parser_incremental_tests.camp`

- G: syntaxLocalizedSyntaxReuse
- G: syntaxReceiverReparse

`camp_parser_recovery_tests.camp`

- G: syntaxMalformedCorpusBounds
- G: syntaxBraceListRecovery
- K: syntaxMalformedTokenFuzz
- K: syntaxParserDepthWidthBounds
- K: syntaxParserCompactTables

`camp_parser_tree_tests.camp`

- K: syntaxImmutableSyntaxTree
- K: syntaxInterpolationSegmentSpans
- K: syntaxCancelledParsing

`camp_syntax_facts_tests.camp`

- G: syntaxNodeFacts
- K: syntaxWordSpellings

`camp_syntax_json_tests.camp`

- K: syntaxMinimalCstJson
- K: syntaxVerboseCstJson
- K: syntaxMissingCstNodes
- K: syntaxIndentedCstJson
- K: syntaxActiveCstProjection
- K: syntaxNullCstJson


### camp-target

`camp_target_catalog_tests.camp`

- K: targetCatalogFacts
- K: targetCallSpecRules
- K: targetContextLifetime
- K: targetSpecSweep


### camp-testsuite

`camp_testsuite_api_tests.camp`

- K: testsuiteApiDirectiveModes
- K: testsuiteApiStandaloneCapture
- K: testsuiteApiProjectCapture
- K: testsuiteApiSelfChecksCatchABrokenProjection
- K: testsuiteApiForeignTypes

`camp_testsuite_discovery_tests.camp`

- K: testsuitePermanentIds
- K: testsuiteDeterministicDiscovery
- K: testsuiteDiscoversCrossModuleFolders
- K: testsuiteDiscoveryFailures
- K: testsuiteExpectedActualLifecycle

`camp_testsuite_harness_tests.camp`

- K: testsuiteDirectiveModes
- K: testsuiteSyntaxCapture
- K: testsuiteExecutionCapture
- K: testsuiteProjectCapture
- K: testsuiteProjectHelperBuilds
- K: testsuiteProjectTargetPolicy
- K: testsuiteProjectDeclaredFacts
- K: testsuiteSeparateEntryCases
- K: testsuiteActiveFixtureRoundTrip

`camp_testsuite_parent_tests.camp`

- K: testsuite01Structure
- K: testsuite02Availability
- K: testsuite03Values
- K: testsuite04Storage
- K: testsuite05Calls
- K: testsuite06Extensions
- K: testsuite07Properties
- K: testsuite08Prep
- K: testsuite09Interpolation
- K: testsuite10Conversions
- K: testsuite11Constness
- K: testsuite12Lifetimes
- K: testsuite13Generics
- K: testsuite14Callables
- K: testsuite15Interfaces
- K: testsuite16Hierarchies
- K: testsuite17Lifecycle
- K: testsuite18Shadow
- K: testsuite19Statements
- K: testsuite20Cleanup
- K: testsuite21Lambdas
- K: testsuite22Async
- K: testsuite23Iterators
- K: testsuite24Attributes


### camp-wir

`camp_wir_tests.camp`

- G: wirGenericInterfaceStorageModel
- K: wirExternNativeImport
- K: wirLogOpcodeEmission
- G: wirIteratorProvenance
- K: wirDeterministicExecutableWir
- K: wirConditionalFunctionRetention
- K: wirImageRecordsTheNaturalRange
- K: wirImageRecordsSpecifierWidths
- K: wirConditionalFunctionSharesOneMappingNode
- K: wirGenericBodyDeduplication
- G: wirConditionalWirOrigins
- G: wirLifecycleWirOrigins
- K: wirStructElementStrideIsBound
- K: wirStructSizeofIsBound
- G: wirNestedStructUsesItsOwnType
- K: wirFixedArrayElementsAreTyped
- G: wirHeapArrayGuardIsBound
- K: wirPointerSizesAreBound
- G: wirStringNativeImport
- K: wirInvalidWirEmission
- K: wirRunLogSink
- G: wirFloatCarrierBitsRoundTrip
- K: wirPortableSizeBinding
- K: wirResumeLogSink
- G: wirRegisterSpill
- K: wirBudgetedLogSink
- K: wirAtomicOpcodeEmission
- K: wirMisspelledAtomicIdentityStaysOrdinary
- K: wirAtomicCapabilityOffAndOn
- K: wirVerificationFailureNamesTheFunction
- K: wirPortableImageLaysOutPerTarget
- K: wirListedItemsFitTheLengthATargetSettles
- K: wirModuleExportsExactlyItsVisibleDeclarations
- K: wirLinkFailureNamesConsumerProviderAndLinkName


### camp-workspace

`camp_incremental_semantics_tests.camp`

- K: workspaceIncrementalBodyDemand
- K: workspaceIncrementalSemanticEdits
- K: workspaceTargetedIncrementalEdits
- K: workspaceSemanticPartitionCache
- G: workspacePartialSemanticAnalysis
- K: workspaceExtensionLookupInvalidation

`camp_incremental_tests.camp`

- K: workspaceSemanticShardReuse
- K: workspaceIncrementalInputChanges
- K: workspaceIncrementalStoreBounds
- K: workspaceIncrementalEditSequences
- K: workspaceInvalidPersistentCache

`camp_source_provider_tests.camp`

- K: workspaceSourceEncoding
- K: workspaceDuplicateSourcePaths
- K: workspaceParentPathNormalization

`camp_source_text_tests.camp`

- K: workspaceInvalidSourceEdits
- K: workspaceImmutableSourceEdits
- K: workspaceLargeSourceEditMemory
- K: workspaceBoundedSourceExtraction

`camp_workspace_package_semantics_tests.camp`

- K: workspaceSourceWirDependencyParity


## Editor queries (B9.T part 5)

`editor/01-queries` goldens (4) cover symbol, definition, documentation, references, outline, workspace search and diagnostics through the compiler service, in the shape an editor sees them, including a two-file module and a source with syntax errors. The B9.8 slice 1-4 query unit tests in camp-service (`camp_service_analysis_tests.camp`) embed their source in the test, so they are tagged for moving: each G/query case becomes a marker in an editor golden when its slice is next touched. They stay K until then. Behaviour found while building the goldens: a clean analysis kept no document paths, so a query by path failed on source without diagnostics (fixed in `compileBuildRequest`, covered by 01-03).
