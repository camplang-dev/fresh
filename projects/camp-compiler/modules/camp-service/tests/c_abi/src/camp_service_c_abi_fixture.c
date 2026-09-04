#include "../bin/build/std_api.h"
#include "../bin/build/camp_cancellation_api.h"
#include "../bin/build/camp_conditional_formula_api.h"
#include "../bin/build/camp_build_load_api.h"
#include "../bin/build/camp_target_catalog_api.h"
#include "../bin/build/camp_conditional_service_api.h"

int campmain(void)
{
	CampCompilerServiceOptions options = {0};
	CampCompilerServiceCreateResult serviceResult = CampCompilerService_begin(options, Std_HeapAllocator);
	if (!CampCompilerServiceCreateResult_succeeded(&serviceResult))
		return 1;
	CampWorkspaceCreateResult workspaceResult = CampCompilerService_createWorkspace(serviceResult.service);
	if (!CampWorkspaceCreateResult_succeeded(&workspaceResult))
	{
		CampCompilerService_destroy(serviceResult.service);
		return 2;
	}

	const char source[] = "void use() { call(value, within allocator); }";
	CampDocumentParseResult parsed = CampWorkspace_parseMemory(
		workspaceResult.workspace,
		(CampDocumentId)1,
		source,
		sizeof(source) - 1,
		NULL,
		Std_HeapAllocator);
	if (!CampDocumentParseResult_succeeded(&parsed))
	{
		CampWorkspace_destroy(workspaceResult.workspace);
		CampCompilerService_destroy(serviceResult.service);
		return 3;
	}
	if (CampCompilerDiagnosticSet_getDiagnosticCount(parsed.diagnostics) != 1)
	{
		CampCompilerDiagnosticSet_destroy(parsed.diagnostics);
		CampSyntaxTree_destroy(parsed.syntaxTree);
		CampWorkspace_destroy(workspaceResult.workspace);
		CampCompilerService_destroy(serviceResult.service);
		return 4;
	}
	CampCompilerDiagnostic diagnostic = {0};
	if (!CampCompilerDiagnosticSet_getDiagnostic(parsed.diagnostics, 0, &diagnostic)
		|| diagnostic.code != CampCompilerDiagnosticCode_SYNTAX_LEGACY_WITHIN_ARGUMENT)
	{
		CampCompilerDiagnosticSet_destroy(parsed.diagnostics);
		CampSyntaxTree_destroy(parsed.syntaxTree);
		CampWorkspace_destroy(workspaceResult.workspace);
		CampCompilerService_destroy(serviceResult.service);
		return 5;
	}
	CampSyntaxNodeDescriptor root = CampSyntaxTree_getRoot(parsed.syntaxTree);
	CampSyntaxChildDescriptor child = {0};
	if (root.id == 0 || !CampSyntaxTree_getChild(parsed.syntaxTree, root.id, 0, &child))
	{
		CampCompilerDiagnosticSet_destroy(parsed.diagnostics);
		CampSyntaxTree_destroy(parsed.syntaxTree);
		CampWorkspace_destroy(workspaceResult.workspace);
		CampCompilerService_destroy(serviceResult.service);
		return 6;
	}

	CampCompilerDiagnosticSet_destroy(parsed.diagnostics);
	CampSyntaxTree_destroy(parsed.syntaxTree);
	CampWorkspace_destroy(workspaceResult.workspace);
	CampCompilerService_destroy(serviceResult.service);
	return 0;
}
