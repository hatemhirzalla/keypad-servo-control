def calc_timer_values(angle):
    # we use the equation:
    # PULSE_WIDTH_LOAD = 65536 - pulse_width
    # OFF_TIME_LOAD = 65536 - (20000 - pulse_width)

    pulse_width = 1000 + (angle * 1000) // 180
    pulse_load = 65536 - pulse_width
    off_load = 65536 - (20000 - pulse_width)

    return pulse_load, off_load


def split_bytes(value):
    return (value >> 8) & 0xFF, value & 0xFF


def generate_lookup_tables():
    tables = {
        'PULSE_HIGH': [],
        'PULSE_LOW': [],
        'OFF_HIGH': [],
        'OFF_LOW': []
    }

    for angle in range(181):
        pulse_val, off_val = calc_timer_values(angle)

        pulse_h, pulse_l = split_bytes(pulse_val)
        off_h, off_l = split_bytes(off_val)

        tables['PULSE_HIGH'].append(pulse_h)
        tables['PULSE_LOW'].append(pulse_l)
        tables['OFF_HIGH'].append(off_h)
        tables['OFF_LOW'].append(off_l)

    return tables


def fmt_table(name, values, org_addr):
    lines = []

    lines.append("; Align to next page" if org_addr > 0x0130 else
                 "; Align to ensure entire table (181 entries + function code) fits in one page")
    lines.append("; We need 181 + 5 instruction overhead = 186 total, so start at beginning of page"
                 if org_addr == 0x0130 else "")
    lines.append(f"\torg\t0x{org_addr:04X}")
    lines.append(f"GET_{name}")
    lines.append(f"\tmovwf\tTEMP_W" + ("\t\t\t; Save W temporarily" if org_addr == 0x0130 else ""))
    lines.append(f"\tmovlw\tHIGH({name}_TABLE)")
    lines.append(f"\tmovwf\tPCLATH")
    lines.append(f"\tmovf\tTEMP_W, W" + ("\t\t; Restore W" if org_addr == 0x0130 else ""))
    lines.append(f"    addwf   PCL, F")
    lines.append(f"{name}_TABLE")

    for idx, val in enumerate(values):
        suffix = f" ; {idx}" if idx == 0 or idx == 180 else ""
        lines.append(f"    retlw 0x{val:02X}{suffix}")

    return "\n".join(filter(None, lines))


def main():
    print(";===============================================")
    print("; SERVO PWM LOOKUP TABLES")
    print(";===============================================")

    tables = generate_lookup_tables()

    table_configs = [
        ('PULSE_HIGH', 0x0130),
        ('PULSE_LOW', 0x0200),
        ('OFF_HIGH', 0x0300),
        ('OFF_LOW', 0x0400)
    ]

    for name, addr in table_configs:
        print()
        print(fmt_table(name, tables[name], addr))


if __name__ == "__main__":
    main()
