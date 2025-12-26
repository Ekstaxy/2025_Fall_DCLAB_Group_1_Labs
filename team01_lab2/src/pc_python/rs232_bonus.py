# 改變資料筆數：line 25, line 67
num_of_data = 3  # key1-3, enc1-3
#!/usr/bin/env python
from serial import Serial, EIGHTBITS, PARITY_NONE, STOPBITS_ONE
from sys import argv

assert len(argv) == 2

print("Initializing serial connection", flush=True)
s = Serial(
    port=argv[1],
    baudrate=115200,
    bytesize=EIGHTBITS,
    parity=PARITY_NONE,
    stopbits=STOPBITS_ONE,
    xonxoff=False,
    rtscts=False
)

print("Reading all key and enc files", flush=True)
# Read all key and enc files
file_pairs = []
key_files = []
enc_files = []

for i in range(1, num_of_data + 1):  # key1-3, enc1-3
    fp_key = open(f'key{i}.bin', 'rb')
    key_files.append(fp_key)
    key = fp_key.read()
    assert len(key) == 64, f"key{i}.bin must be 64 bytes"
    file_pairs.append(('key', key))
    
    fp_enc = open(f'enc{i}.bin', 'rb')
    enc_files.append(fp_enc)
    enc = fp_enc.read()
    assert len(enc) % 32 == 0, f"enc{i}.bin length must be multiple of 32"
    file_pairs.append(('enc', enc))

print("Building structure message (32 bytes = 256 bits)", flush=True)
# Build structure message (32 bytes = 256 bits)
structure_bits = []
for ftype, data in file_pairs:
    num_chunks = len(data) // 32
    if ftype == 'key':
        structure_bits.extend(['0'] * num_chunks)  # key => 0
    else:  # enc
        structure_bits.extend(['1'] * num_chunks)  # enc => 1

# Pad to 256 bits and convert to bytes
structure_bits.extend(['0'] * (256 - len(structure_bits)))

# Reverse the sequence of structure bits
structure_bits = structure_bits[::-1]

structure_bytes = bytearray()
for i in range(0, 256, 8):
    byte_str = ''.join(structure_bits[i:i+8])
    structure_bytes.append(int(byte_str, 2))

print("Structure bytes in binary:", ''.join(f'{byte:08b}' for byte in structure_bytes), flush=True)

print("Sending structure header (32 bytes)", flush=True)
# Send structure header (32 bytes)
s.write(structure_bytes)

print("Opening all dec files for writing", flush=True)
# Open all dec files for writing
dec_files = [open(f'dec{i}.txt', 'wb') for i in range(1, num_of_data + 1)]  # dec1-3
dec_idx = 0

print("Sending data and receiving decrypted results", flush=True)
# Send data and receive decrypted results
for ftype, data in file_pairs:
    for i in range(0, len(data), 32):
        s.write(data[i:i+32])

        print(f"Sent {ftype} chunk, waiting for response...", flush=True)
        if ftype == 'enc':
            # Read decrypted data (31 bytes per 32 bytes sent)
            dec = s.read(31)
            print("Received decrypted chunk", flush=True)
            dec_files[dec_idx].write(dec)
            print("Wrote decrypted chunk to file", flush=True)
    
    if ftype == 'enc':
        dec_idx += 1

print("Closing all files", flush=True)
# Close all files
for fp in key_files:
    fp.close()
for fp in enc_files:
    fp.close()
for fp in dec_files:
    fp.close()