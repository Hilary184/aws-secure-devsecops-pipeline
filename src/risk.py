def classify_transaction(amount):
    if isinstance(amount, bool) or not isinstance(amount, (int, float)):
        raise TypeError('Amount must be numeric')
    if amount < 0:
        raise ValueError('Amount cannot be negative')
    return 'REVIEW_REQUIRED' if amount >= 10000 else 'STANDARD_REVIEW'

import subprocess

def insecure_example(command):
    subprocess.run(command, shell=True)
