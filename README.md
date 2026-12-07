# Keypad-Controlled Servo Motor

This project was developed for an Embedded Systems course using a PIC16F877A microcontroller programmed in Assembly language.

The system reads input from a 4×4 keypad and rotates a servo motor to predefined angles. A four-digit seven-segment display provides real-time feedback of the selected angle.

## Tools
- PIC16F877A
- Assembly Language
- MPLAB
- Proteus

## Repository Contents
- `TripleA.asm` – Main Assembly source code
- `servo_lookup.inc` – Servo lookup table
- `servo_lookup_table_gen.py` – Python script used to generate the lookup table
- `ServoMotor.pdsprj` – Proteus simulation project

## Circuit

![Proteus Circuit](circuit.png)

Developed as part of an Embedded Systems course in a team of three.
