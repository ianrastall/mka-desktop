#include "internal.h"
static unsigned seed = 11;
static unsigned random_byte(void)
{
    seed = seed * 1664525u + 1013904223u;
    return seed >> 24;
}
static void bench(bool (*fn)(const uint8_t *, size_t), const char *name, uint8_t *s, size_t n)
{
    LARGE_INTEGER a, b, f;
    unsigned result = 0;
    QueryPerformanceFrequency(&f);
    QueryPerformanceCounter(&a);
    for (int i = 0; i < 64; i++)
        result += fn(s, n);
    QueryPerformanceCounter(&b);
    printf("%s %.3f ms per 8 MiB (%u)\n", name,
           1000.0 * (double)(b.QuadPart - a.QuadPart) / (double)f.QuadPart / 64.0, result);
}
int main(void)
{
    size_t n = 8 * 1024 * 1024;
    uint8_t *s = malloc(n);
    if (!s)
        return 1;
    for (size_t i = 0; i < n; i++)
        s[i] = i % 80 ? (uint8_t)('a' + random_byte() % 26) : 10;
    bench(legal_c, "C", s, n);
#ifdef TEST_MASM
    bench(legal_asm, "MASM", s, n);
    for (size_t offset = 0; offset < 32; offset++)
        for (size_t len = 0; len < 300; len++)
        {
            if (!legal_asm(s + offset, len))
                return 2;
            if (len)
            {
                size_t j = offset + random_byte() % len;
                for (unsigned c = 0; c < 256; c++)
                {
                    s[j] = (uint8_t)c;
                    if (legal_c(s + offset, len) != legal_asm(s + offset, len))
                        return 3;
                }
                s[j] = 'x';
            }
        }
#else
    (void)seed;
#endif
    free(s);
    return 0;
}
