#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <wchar.h>
#else
#include <dirent.h>
#include <errno.h>
#include <sys/stat.h>
#include <sys/types.h>
#endif

enum
{
    CAMP_CLI_IO_OK = 0,
    CAMP_CLI_IO_UNKNOWN,
    CAMP_CLI_IO_INVALID_ARGUMENT,
    CAMP_CLI_IO_NOT_SUPPORTED,
    CAMP_CLI_IO_NOT_FOUND,
    CAMP_CLI_IO_ALREADY_EXISTS,
    CAMP_CLI_IO_PERMISSION_DENIED,
    CAMP_CLI_IO_BUSY,
    CAMP_CLI_IO_INTERRUPTED,
    CAMP_CLI_IO_WOULD_BLOCK,
    CAMP_CLI_IO_TOO_MANY_OPEN_FILES,
    CAMP_CLI_IO_PATH_TOO_LONG,
    CAMP_CLI_IO_NO_SPACE,
    CAMP_CLI_IO_READ_ONLY,
    CAMP_CLI_IO_IS_DIRECTORY,
    CAMP_CLI_IO_NOT_DIRECTORY,
    CAMP_CLI_IO_DIRECTORY_NOT_EMPTY,
    CAMP_CLI_IO_BROKEN_PIPE,
    CAMP_CLI_IO_IO,
    CAMP_CLI_IO_NO_MEMORY,
    CAMP_CLI_IO_TIMEOUT
};

static void camp_cli_set_error(int *error, int value)
{
    if (error != NULL)
        *error = value;
}

#if defined(_WIN32)

typedef struct camp_cli_directory
{
    HANDLE find;
    WIN32_FIND_DATAW entry;
    int has_entry;
} camp_cli_directory;

static int camp_cli_error_from_windows(DWORD error)
{
    switch (error)
    {
        case ERROR_SUCCESS: return CAMP_CLI_IO_OK;
        case ERROR_FILE_NOT_FOUND:
        case ERROR_PATH_NOT_FOUND: return CAMP_CLI_IO_NOT_FOUND;
        case ERROR_ACCESS_DENIED:
        case ERROR_SHARING_VIOLATION: return CAMP_CLI_IO_PERMISSION_DENIED;
        case ERROR_TOO_MANY_OPEN_FILES: return CAMP_CLI_IO_TOO_MANY_OPEN_FILES;
        case ERROR_FILENAME_EXCED_RANGE: return CAMP_CLI_IO_PATH_TOO_LONG;
        case ERROR_NOT_ENOUGH_MEMORY:
        case ERROR_OUTOFMEMORY: return CAMP_CLI_IO_NO_MEMORY;
        case ERROR_INVALID_PARAMETER:
        case ERROR_INVALID_HANDLE: return CAMP_CLI_IO_INVALID_ARGUMENT;
        case ERROR_OPERATION_ABORTED: return CAMP_CLI_IO_INTERRUPTED;
        case ERROR_NOT_SUPPORTED: return CAMP_CLI_IO_NOT_SUPPORTED;
        default: return CAMP_CLI_IO_IO;
    }
}

static wchar_t *camp_cli_utf8_to_wide(const char *path, int *error)
{
    int required;
    wchar_t *result;

    if (path == NULL)
    {
        camp_cli_set_error(error, CAMP_CLI_IO_INVALID_ARGUMENT);
        return NULL;
    }
    required = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (required <= 0)
    {
        camp_cli_set_error(error, camp_cli_error_from_windows(GetLastError()));
        return NULL;
    }
    result = (wchar_t *)malloc((size_t)required * sizeof(wchar_t));
    if (result == NULL)
    {
        camp_cli_set_error(error, CAMP_CLI_IO_NO_MEMORY);
        return NULL;
    }
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, result, required) <= 0)
    {
        camp_cli_set_error(error, camp_cli_error_from_windows(GetLastError()));
        free(result);
        return NULL;
    }
    return result;
}

void *camp_cli_directory_open(const char *path, int *error)
{
    wchar_t *wide_path;
    wchar_t *pattern;
    size_t path_length;
    camp_cli_directory *directory;

    wide_path = camp_cli_utf8_to_wide(path, error);
    if (wide_path == NULL)
        return NULL;
    path_length = wcslen(wide_path);
    pattern = (wchar_t *)malloc((path_length + 3) * sizeof(wchar_t));
    if (pattern == NULL)
    {
        free(wide_path);
        camp_cli_set_error(error, CAMP_CLI_IO_NO_MEMORY);
        return NULL;
    }
    wcscpy(pattern, wide_path);
    if (path_length != 0 && pattern[path_length - 1] != L'\\' && pattern[path_length - 1] != L'/')
        pattern[path_length++] = L'\\';
    pattern[path_length++] = L'*';
    pattern[path_length] = L'\0';
    directory = (camp_cli_directory *)calloc(1, sizeof(*directory));
    if (directory == NULL)
    {
        free(pattern);
        free(wide_path);
        camp_cli_set_error(error, CAMP_CLI_IO_NO_MEMORY);
        return NULL;
    }
    directory->find = FindFirstFileW(pattern, &directory->entry);
    free(pattern);
    if (directory->find == INVALID_HANDLE_VALUE)
    {
        DWORD native_error = GetLastError();
        DWORD attributes = GetFileAttributesW(wide_path);
        free(wide_path);
        if (attributes != INVALID_FILE_ATTRIBUTES && (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0
            && native_error == ERROR_FILE_NOT_FOUND)
        {
            directory->has_entry = 0;
            camp_cli_set_error(error, CAMP_CLI_IO_OK);
            return directory;
        }
        free(directory);
        camp_cli_set_error(error, camp_cli_error_from_windows(native_error));
        return NULL;
    }
    free(wide_path);
    directory->has_entry = 1;
    camp_cli_set_error(error, CAMP_CLI_IO_OK);
    return directory;
}

int camp_cli_directory_read(
    void *handle,
    char *name,
    uintptr_t capacity,
    uintptr_t *length,
    int *is_directory,
    int *error)
{
    camp_cli_directory *directory = (camp_cli_directory *)handle;

    if (directory == NULL || name == NULL || length == NULL || is_directory == NULL || capacity == 0)
    {
        camp_cli_set_error(error, CAMP_CLI_IO_INVALID_ARGUMENT);
        return -1;
    }
    while (directory->has_entry)
    {
        WIN32_FIND_DATAW entry = directory->entry;
        int required;
        if (!FindNextFileW(directory->find, &directory->entry))
        {
            DWORD native_error = GetLastError();
            directory->has_entry = 0;
            if (native_error != ERROR_NO_MORE_FILES)
            {
                camp_cli_set_error(error, camp_cli_error_from_windows(native_error));
                return -1;
            }
        }
        if (wcscmp(entry.cFileName, L".") == 0 || wcscmp(entry.cFileName, L"..") == 0)
            continue;
        required = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, entry.cFileName, -1, NULL, 0, NULL, NULL);
        if (required <= 0)
        {
            camp_cli_set_error(error, camp_cli_error_from_windows(GetLastError()));
            return -1;
        }
        if ((uintptr_t)required > capacity)
        {
            camp_cli_set_error(error, CAMP_CLI_IO_PATH_TOO_LONG);
            return -1;
        }
        if (WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, entry.cFileName, -1, name, required, NULL, NULL) <= 0)
        {
            camp_cli_set_error(error, camp_cli_error_from_windows(GetLastError()));
            return -1;
        }
        *length = (uintptr_t)(required - 1);
        *is_directory = (entry.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0
            && (entry.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0;
        camp_cli_set_error(error, CAMP_CLI_IO_OK);
        return 1;
    }
    camp_cli_set_error(error, CAMP_CLI_IO_OK);
    return 0;
}

void camp_cli_directory_close(void *handle)
{
    camp_cli_directory *directory = (camp_cli_directory *)handle;
    if (directory == NULL)
        return;
    if (directory->find != INVALID_HANDLE_VALUE && directory->find != NULL)
        FindClose(directory->find);
    free(directory);
}

#else

typedef struct camp_cli_directory
{
    DIR *directory;
    char *path;
} camp_cli_directory;

static int camp_cli_error_from_errno(int value)
{
    switch (value)
    {
        case ENOENT: return CAMP_CLI_IO_NOT_FOUND;
        case EACCES: return CAMP_CLI_IO_PERMISSION_DENIED;
        case EMFILE:
        case ENFILE: return CAMP_CLI_IO_TOO_MANY_OPEN_FILES;
        case ENAMETOOLONG: return CAMP_CLI_IO_PATH_TOO_LONG;
        case ENOMEM: return CAMP_CLI_IO_NO_MEMORY;
        case ENOTDIR: return CAMP_CLI_IO_NOT_DIRECTORY;
        case EINTR: return CAMP_CLI_IO_INTERRUPTED;
        default: return CAMP_CLI_IO_IO;
    }
}

void *camp_cli_directory_open(const char *path, int *error)
{
    camp_cli_directory *result;
    size_t length;

    if (path == NULL)
    {
        camp_cli_set_error(error, CAMP_CLI_IO_INVALID_ARGUMENT);
        return NULL;
    }
    result = (camp_cli_directory *)calloc(1, sizeof(*result));
    if (result == NULL)
    {
        camp_cli_set_error(error, CAMP_CLI_IO_NO_MEMORY);
        return NULL;
    }
    length = strlen(path);
    result->path = (char *)malloc(length + 1);
    if (result->path == NULL)
    {
        free(result);
        camp_cli_set_error(error, CAMP_CLI_IO_NO_MEMORY);
        return NULL;
    }
    memcpy(result->path, path, length + 1);
    result->directory = opendir(result->path);
    if (result->directory == NULL)
    {
        int native_error = errno;
        free(result->path);
        free(result);
        camp_cli_set_error(error, camp_cli_error_from_errno(native_error));
        return NULL;
    }
    camp_cli_set_error(error, CAMP_CLI_IO_OK);
    return result;
}

int camp_cli_directory_read(
    void *handle,
    char *name,
    uintptr_t capacity,
    uintptr_t *length,
    int *is_directory,
    int *error)
{
    camp_cli_directory *directory = (camp_cli_directory *)handle;
    struct dirent *entry;

    if (directory == NULL || name == NULL || length == NULL || is_directory == NULL || capacity == 0)
    {
        camp_cli_set_error(error, CAMP_CLI_IO_INVALID_ARGUMENT);
        return -1;
    }
    for (;;)
    {
        size_t name_length;
        size_t path_length;
        char *child;
        struct stat info;

        errno = 0;
        entry = readdir(directory->directory);
        if (entry == NULL)
        {
            if (errno != 0)
            {
                camp_cli_set_error(error, camp_cli_error_from_errno(errno));
                return -1;
            }
            camp_cli_set_error(error, CAMP_CLI_IO_OK);
            return 0;
        }
        if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0)
            continue;
        name_length = strlen(entry->d_name);
        if (name_length + 1 > capacity)
        {
            camp_cli_set_error(error, CAMP_CLI_IO_PATH_TOO_LONG);
            return -1;
        }
        path_length = strlen(directory->path);
        child = (char *)malloc(path_length + name_length + 2);
        if (child == NULL)
        {
            camp_cli_set_error(error, CAMP_CLI_IO_NO_MEMORY);
            return -1;
        }
        memcpy(child, directory->path, path_length);
        if (path_length != 0 && child[path_length - 1] != '/')
            child[path_length++] = '/';
        memcpy(child + path_length, entry->d_name, name_length + 1);
        if (lstat(child, &info) != 0)
        {
            int native_error = errno;
            free(child);
            camp_cli_set_error(error, camp_cli_error_from_errno(native_error));
            return -1;
        }
        free(child);
        memcpy(name, entry->d_name, name_length + 1);
        *length = (uintptr_t)name_length;
        *is_directory = S_ISDIR(info.st_mode) != 0;
        camp_cli_set_error(error, CAMP_CLI_IO_OK);
        return 1;
    }
}

void camp_cli_directory_close(void *handle)
{
    camp_cli_directory *directory = (camp_cli_directory *)handle;
    if (directory == NULL)
        return;
    if (directory->directory != NULL)
        closedir(directory->directory);
    free(directory->path);
    free(directory);
}

#endif
