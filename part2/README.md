# Part II Bitcoin hashing

The course handout lists December 11, 2026 at 11:59 PM as the deadline. The five starter files come from the supplied Part II archive. The RTL currently declares the interface and constants. Functional implementation is pending.

## Start here

1. From `part2/sim`, open ModelSim and run `do compile.do`. Load `work.tb_bitcoin_hash` after compilation. The supplied testbench expects a working controller before it can finish.
2. Open `quartus/bitcoin_hash.qpf` for synthesis after implementing the controller and datapath. The project selects Arria II GX EP2AGX45DF29I5.
3. Use the verified [Part I SHA datapath](../sha256/rtl/simplified_sha256.sv) as the baseline for compression and SHA optimization.

## Team plan

| Task | Owner | Status | Evidence / PR |
|---|---|---|---|
| Import starter files and configure ModelSim and Quartus | Setup | Complete | [Setup commit](https://github.com/LawrenceL05/ece111-final-project/commit/6b2d395584829f7caff677a29bf3b6147ec4f8d6). Starter and testbench compiled and loaded in ModelSim. |
| Read the 19-word header and compute the shared first-block hash | Lawrence | Complete | [Verified implementation and testbench](https://github.com/LawrenceL05/ece111-final-project/commit/0171ab8480e221491dde3ef2cf7103117081d38a). ModelSim matched all eight midstate words and all three saved header words. |
| Implement serial double hashing for nonces 0–15 and write the 16 H0 results | Lawrence | Complete | [Serial RTL](https://github.com/LawrenceL05/ece111-final-project/blob/c705991b2c1c69cdea241233141a4153426e7f40/part2/rtl/bitcoin_hash.sv) and [course ModelSim transcript](https://github.com/LawrenceL05/ece111-final-project/blob/c705991b2c1c69cdea241233141a4153426e7f40/part2/evidence/serial-modelsim-transcript.txt). All 16 H0 results matched in 2,203 cycles. |
| Implement the parallel nonce design and compare it with the serial design | Lawrence | Complete | [Verified RTL and reports](https://github.com/LawrenceL05/ece111-final-project/tree/967d6d3/part2). All 16 results matched in 383 cycles. |
| Optimize simplified SHA-256 and compare it with the Part I baseline | Lawrence | Complete | [Optimized RTL, ModelSim transcript and Quartus reports](https://github.com/LawrenceL05/ece111-final-project/tree/5785ca3/part2/sha256). All eight words matched in 185 cycles. Area fell from 3,368 to 2,246 and Fmax rose from 156.47 to 191.28 MHz. |
| Verify both cores and capture passing transcripts and waveforms | Lawrence | Complete | [Course transcripts, waveform screenshots and full VCD traces](https://github.com/LawrenceL05/ece111-final-project/tree/e43b50c/part2/evidence/verification). Parallel Bitcoin matched all 16 H0 writes in 383 cycles. Optimized SHA-256 matched all eight digest writes in 185 cycles. |
| Run Quartus and record area, timing, and cycle counts for each design | Unassigned | Not started | |
| Complete the report, both summary workbooks, and submission ZIP | Both | Not started | |

## Implementation milestones

- Read the 19 header words starting at message_addr. Compute the first block once and retain its eight-word intermediate hash.
- Implement serial double hashing for nonces 0 through 15. Continue the first hash from the intermediate state and initialize the second SHA with the standard constants. Write one final H0 per nonce at output_addr through output_addr + 15.
- Verify all 16 outputs with the supplied testbench. Compare serial and parallel architectures and evaluate SHA optimization using measured cycles, Fmax, area and area-delay.
- Check zero block-memory bits, no inferred latches or megafunctions, and clk as the only clock with mem_clk driven by clk. Capture the Slow 900 mV 100 C Fmax.

## Submission evidence

The serial design used 1,560 ALUTs and 1,179 registers at 129.89 MHz. Eight lanes used 10,416 ALUTs and 6,555 registers at 118.13 MHz. For all 16 nonces, latency at the Slow 900 mV, 100 °C Fmax fell from 16.96 to 3.24 µs. Both designs used zero block-memory bits.

Handout pp. 28�31 specify RTL and testbenches, passing simulation transcripts and waveforms, fitter and static timing reports for both SHA and Bitcoin hashing, and separate completed summary workbooks. Include the Bitcoin resource and timing screenshots in the report. Keep filled student information in the private submission package.
