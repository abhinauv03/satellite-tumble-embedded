/* Raspberry Pi runner for the generated MATLAB CNN (cnn_predict).
 *   ./tumble_cnn <image.bin>   -> classify one 128x128 spectrogram (demo)
 *   ./tumble_cnn <folder>      -> full test: accuracy, parity vs MATLAB, latency, memory
 * Image files are raw float32, 128x128, column-major (exactly as written by MATLAB).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>
#include <sys/stat.h>
#include <sys/resource.h>
#include "cnn_predict.h"

#define NPIX 16384
static const char *CLS[3] = {"Slow", "Medium", "Fast"};

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1e3 + ts.tv_nsec / 1e6;
}
static int cmp_d(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return (x > y) - (x < y);
}
static int argmax3(const float *s) {
    int k = 0;
    if (s[1] > s[k]) k = 1;
    if (s[2] > s[k]) k = 2;
    return k;
}

static int single_image(const char *path) {
    static float img[NPIX];
    float sc[3];
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); return 1; }
    size_t n = fread(img, sizeof(float), NPIX, f);
    fclose(f);
    if (n != NPIX) { fprintf(stderr, "Expected %d floats, got %zu\n", NPIX, n); return 1; }
    double t0 = now_ms();
    cnn_predict(img, sc);
    double t1 = now_ms();
    int k = argmax3(sc);
    printf("File      : %s\n", path);
    printf("Predicted : %s\n", CLS[k]);
    printf("Scores    : slow %.4f  medium %.4f  fast %.4f\n", sc[0], sc[1], sc[2]);
    printf("Inference : %.2f ms\n", t1 - t0);
    return 0;
}

static int benchmark(const char *dir) {
    char p[600], line[256];
    snprintf(p, sizeof p, "%s/test_images.bin", dir);
    FILE *f = fopen(p, "rb");
    if (!f) { perror(p); return 1; }
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    rewind(f);
    int N = (int)(sz / ((long)NPIX * (long)sizeof(float)));
    float *X = malloc((size_t)N * NPIX * sizeof(float));
    if (!X || fread(X, sizeof(float), (size_t)N * NPIX, f) != (size_t)N * NPIX) {
        fprintf(stderr, "Could not read %s\n", p); return 1;
    }
    fclose(f);

    int *lab = malloc(N * sizeof(int));
    int *snr = malloc(N * sizeof(int));
    snprintf(p, sizeof p, "%s/test_labels.csv", dir);
    f = fopen(p, "r");
    if (!f) { perror(p); return 1; }
    if (!fgets(line, sizeof line, f)) return 1;                 /* header */
    for (int i = 0; i < N; i++) {
        int idx, tc; float s;
        if (!fgets(line, sizeof line, f) || sscanf(line, "%d,%d,%f", &idx, &tc, &s) != 3) {
            fprintf(stderr, "Bad labels line %d\n", i); return 1;
        }
        lab[i] = tc; snr[i] = (int)lroundf(s);
    }
    fclose(f);

    float *ms = malloc((size_t)N * 3 * sizeof(float));
    snprintf(p, sizeof p, "%s/test_scores_matlab.csv", dir);
    f = fopen(p, "r");
    if (!f) { perror(p); return 1; }
    for (int i = 0; i < N; i++) {
        if (!fgets(line, sizeof line, f) ||
            sscanf(line, "%f,%f,%f", &ms[3*i], &ms[3*i+1], &ms[3*i+2]) != 3) {
            fprintf(stderr, "Bad MATLAB-score line %d\n", i); return 1;
        }
    }
    fclose(f);

    float sc[3];
    for (int i = 0; i < 30; i++) cnn_predict(X, sc);            /* warm-up, not timed */

    double *t = malloc(N * sizeof(double));
    int correct = 0, agree = 0;
    double maxdiff = 0, sum = 0;
    int lv[32], lc[32], lk[32], nl = 0;
    for (int i = 0; i < N; i++) {
        double t0 = now_ms();
        cnn_predict(X + (size_t)i * NPIX, sc);
        t[i] = now_ms() - t0;
        sum += t[i];
        int pred = argmax3(sc);
        int mpred = argmax3(&ms[3*i]);
        correct += (pred == lab[i]);
        agree   += (pred == mpred);
        for (int c = 0; c < 3; c++) {
            double d = fabs((double)sc[c] - (double)ms[3*i + c]);
            if (d > maxdiff) maxdiff = d;
        }
        int j = 0;
        while (j < nl && lv[j] != snr[i]) j++;
        if (j == nl) { lv[nl] = snr[i]; lc[nl] = 0; lk[nl] = 0; nl++; }
        lc[j]++; lk[j] += (pred == lab[i]);
    }
    double *ts = malloc(N * sizeof(double));
    memcpy(ts, t, N * sizeof(double));
    qsort(ts, N, sizeof(double), cmp_d);
    struct rusage ru;
    getrusage(RUSAGE_SELF, &ru);

    printf("\n===== RESULTS on %d test images =====\n", N);
    printf("Pi accuracy                  : %.2f %%\n", 100.0 * correct / N);
    printf("Same class as MATLAB         : %.2f %%  (%d of %d)\n", 100.0 * agree / N, agree, N);
    printf("Max |score difference|       : %.2e  (vs MATLAB)\n", maxdiff);
    printf("Latency per image (ms)       : mean %.2f | median %.2f | p95 %.2f | max %.2f\n",
           sum / N, ts[N / 2], ts[(int)(0.95 * (N - 1))], ts[N - 1]);
    printf("Throughput                   : %.1f images/s\n", 1000.0 * N / sum);
    printf("Peak memory (RSS, incl. data): %.1f MB\n", ru.ru_maxrss / 1024.0);
    printf("Accuracy by SNR level        :\n");
    for (int a = 0; a < nl; a++)
        for (int b = a + 1; b < nl; b++)
            if (lv[b] < lv[a]) {
                int x = lv[a]; lv[a] = lv[b]; lv[b] = x;
                x = lc[a]; lc[a] = lc[b]; lc[b] = x;
                x = lk[a]; lk[a] = lk[b]; lk[b] = x;
            }
    for (int a = 0; a < nl; a++)
        printf("   %4d dB : %.1f %%  (%d images)\n", lv[a], 100.0 * lk[a] / lc[a], lc[a]);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "Usage: %s <image.bin | folder>\n", argv[0]); return 1; }
    struct stat st;
    if (stat(argv[1], &st) != 0) { perror(argv[1]); return 1; }
    return S_ISDIR(st.st_mode) ? benchmark(argv[1]) : single_image(argv[1]);
}
