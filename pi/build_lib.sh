#!/bin/bash
# Builds libcnn.so (the CNN as a shared library) so Python can call it.
# Run from inside the pi_package folder:   bash build_lib.sh
cd "$(dirname "$0")" || exit 1
SRC=$(find codegen -name '*.c' -not -path '*/interface/*' -not -path '*/examples/*' -not -name 'main.c')
INC=$(find codegen -name '*.h' -not -path '*/interface/*' -not -path '*/examples/*' -printf '-I%h\n' | sort -u)
if gcc -O3 -march=native -fopenmp -shared -fPIC -o libcnn.so $SRC $INC -lm; then
    echo "LIBRARY OK"
    ls -l libcnn.so
else
    echo "LIBRARY BUILD FAILED - take a photo of the messages above and send it to Claude"
    exit 1
fi
