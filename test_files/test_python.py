# Test Python file for hover functionality
# Position cursor on words like 're', 'len', 'str', 'print' and press K

import os
import re
import sys
import random

import numpy as np  # hover on 'numpy'


def test_function():
    """function to test hover functionality
    parameters:
        x: None
        y: None
    """

    # Test hover on these words:
    text = "hello world"
    length = len(text)  # hover on 'len'
    pattern = re.compile(r"\w+")  # hover on 're'
    matches = pattern.findall(text)

    print(matches)  # hover on 'print'

    return str(length)  # hover on 'str'


# OJO: Es una prueba para ver si funciona el hover en palabras como 'for', 'in', 'range', 'random', 'print', etc.
##
## Agregar todo para hacer después
# PENDIENTE: Esta es una prueba para ver si funciona el hover en palabras como 'for', 'in', 'range', 'random', 'print', etc.
##

for i in range(5):  # hover on 'range'
    random_number = random.randint(1, 10)  # hover on 'random'
    print(random_number)

test_function
