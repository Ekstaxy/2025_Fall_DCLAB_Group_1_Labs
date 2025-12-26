# 2025 Fall DCLAB Group 1 Labs

This repository contains the lab work for Group 1 in the 2025 Fall Digital Circuit Lab (DCLAB) course.

## Repository Structure

### [team01_lab1](team01_lab1)
- **Description**: Basic SystemVerilog design on DE2-115.
- **Key Files**:
  - `src/Top.sv`
  - `src/DE2_115/DE2_115.sv`

### [team01_lab2](team01_lab2)
- **Description**: RSA 256-bit Encryption/Decryption Core implementation with Qsys integration and RS232 communication.
- **Key Files**:
  - `src/Rsa256Core.sv`: Core RSA logic.
  - `src/Rsa256Wrapper_bonus.sv`: Wrapper for the RSA core.
  - `src/pc_python/rs232_bonus.py`: Python script for RS232 communication.

### [team01_lab3](team01_lab3)
- **Description**: Audio Digital Signal Processing (DSP) lab involving audio recording, playback, and I2C configuration.
- **Key Files**:
  - `src/AudDSP.sv`: Audio DSP logic.
  - `src/AudPlayer.sv`: Audio player module.
  - `src/AudRecorder.sv`: Audio recorder module.
  - `src/I2cInitializer.sv`: I2C initialization for audio codec.
