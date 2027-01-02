#include "internal.h"
#include <shlobj.h>
struct Block
{
    Block *next;
};
void *take(Pool *p, size_t n)
{
    if (n > 512u * 1024 * 1024 - p->used)
        return NULL;
    Block *b = calloc(1, sizeof *b + n);
    if (!b)
        return NULL;
    b->next = p->head;
    p->head = b;
    p->used += n;
    return b + 1;
}
void clear(Pool *p)
{
    while (p->head)
    {
        Block *b = p->head;
        p->head = b->next;
        free(b);
    }
    p->used = 0;
}
Bytes str(const char *s)
{
    return (Bytes){(const uint8_t *)s, s ? strlen(s) : 0};
}
const char *ptr(Bytes b)
{
    return b.data ? (const char *)b.data : "";
}
Bytes join(Pool *p, Bytes a, const char *tail)
{
    size_t len = strlen(tail);
    if (a.size > INT_MAX || (!a.data && a.size) || len > INT_MAX)
        return (Bytes){0};
    char *s = take(p, a.size + len + 1);
    if (!s)
        return (Bytes){0};
    memcpy(s, ptr(a), a.size);
    memcpy(s + a.size, tail, len);
    return (Bytes){(uint8_t *)s, a.size + len};
}
Bytes copy(Pool *p, Bytes b)
{
    return join(p, b, "");
}
bool eq(Bytes a, const char *b)
{
    return a.size == strlen(b) && !_strnicmp(ptr(a), b, a.size);
}
wchar_t *wide(Pool *p, Bytes b)
{
    if (!b.size || b.size > INT_MAX || !b.data || memchr(b.data, 0, b.size))
        return NULL;
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, ptr(b), (int)b.size, NULL, 0);
    wchar_t *w = n ? take(p, ((size_t)n + 1) * sizeof *w) : NULL;
    return w && MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, ptr(b), (int)b.size, w, n) ? w : NULL;
}
Bytes utf8(Pool *p, const wchar_t *w)
{
    int n = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, -1, NULL, 0, NULL, NULL);
    char *s = n ? take(p, (size_t)n) : NULL;
    return s && WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, -1, s, n, NULL, NULL) ? str(s) : (Bytes){0};
}
Bytes default_data(Pool *p)
{
    wchar_t path[MAX_PATH];
    if (FAILED(SHGetFolderPathW(NULL, CSIDL_LOCAL_APPDATA, NULL, 0, path)))
        return (Bytes){0};
    return join(p, utf8(p, path), "\\Jupiter\\MkaPlayer");
}
bool exists(Bytes b)
{
    Pool p = {0};
    wchar_t *w = wide(&p, b);
    DWORD a = w ? GetFileAttributesW(w) : INVALID_FILE_ATTRIBUTES;
    clear(&p);
    return a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY);
}
bool mkdirs(Bytes b)
{
    Pool p = {0};
    wchar_t *w = wide(&p, b);
    if (w)
        for (wchar_t *c = w; *c; c++)
            if (*c == '/')
                *c = '\\';
    int rc = w ? SHCreateDirectoryExW(NULL, w, NULL) : ERROR_INVALID_NAME;
    clear(&p);
    return rc == ERROR_SUCCESS || rc == ERROR_ALREADY_EXISTS;
}
Bytes sidecar(Pool *p, Bytes path, const char *suffix, size_t maxsize)
{
    if (path.size < 5)
        return (Bytes){0};
    path.size -= 5;
    wchar_t *w = wide(p, join(p, path, suffix));
    FILE *f = NULL;
    if (!w || _wfopen_s(&f, w, L"rb"))
        return (Bytes){0};
    int64_t n = _fseeki64(f, 0, SEEK_END) ? -1 : _ftelli64(f);
    rewind(f);
    uint8_t *s = n > 0 && (uint64_t)n <= maxsize ? take(p, (size_t)n + 1) : NULL;
    bool ok = s && fread(s, 1, (size_t)n, f) == (size_t)n;
    fclose(f);
    return ok ? (Bytes){s, (size_t)n} : (Bytes){0};
}
bool legal_c(const uint8_t *data, size_t n)
{
    for (size_t i = 0; i < n; i++)
    {
        unsigned x = data[i];
        if (x < 32 && x != 9 && x != 10 && x != 13)
            return false;
    }
    return true;
}
bool legal(Bytes b)
{
#ifdef SOPHIA_PORTABLE
    return legal_c(b.data, b.size);
#else
    return legal_asm(b.data, b.size);
#endif
}
static _Thread_local const char *error_text;
int fail(const char *msg)
{
    error_text = msg;
    return 1;
}
int32_t mka_last_error(Bytes *b)
{
    if (!b)
        return 1;
    *b = str(error_text);
    return 0;
}
