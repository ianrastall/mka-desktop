#include "internal.h"
// Three independent 3 MiB song XML blocks exercise the full Studio document reader.
int main(void)
{
    const size_t n = 3u * 1024 * 1024;
    Album *a = calloc(1, sizeof *a);
    char *data = malloc(4 * n);
    if (!data || !a)
        return 1;
    a->meta.chapter_count = 3;
    a->meta.duration = 30;
    char *p = data;
    p += sprintf_s(p, 256, "Sophia Studio project 1\n3\n0\n0\n0\n\n0\n\n0\n\n0\n\n");
    for (int i = 0; i < 3; i++)
    {
        a->chapters[i].start = i * 10;
        a->chapters[i].end = (i + 1) * 10;
        p += sprintf_s(p, 256, "%d\n%d\n10000000\n0\n1\nA\n%zu\n", i * 10000000, (i + 1) * 10000000, n);
        memcpy(p, "<song>", 6);
        memset(p + 6, ' ', n - 13);
        memcpy(p + n - 7, "</song>\n", 8);
        p += n + 1;
    }
    a->project = (Bytes){(uint8_t *)data, (size_t)(p - data)};
    LARGE_INTEGER begin, end, freq;
    QueryPerformanceFrequency(&freq);
    QueryPerformanceCounter(&begin);
    for (int i = 0; i < 12; i++)
        if (!validate_project(a))
            return 2;
    QueryPerformanceCounter(&end);
    printf("Full project %.3f ms\n",
           1000. * (double)(end.QuadPart - begin.QuadPart) / (double)freq.QuadPart / 12.);
    free(data);
    free(a);
    return 0;
}
