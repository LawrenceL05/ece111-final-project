# Part II Bitcoin hashing

The course handout lists December 11, 2026 at 11:59 PM as the deadline. The five starter files come from the supplied Part II archive. The RTL currently declares the interface and constants. Functional implementation is pending.

## Start here

1. From `part2/sim`, open ModelSim and run `do compile.do`. Load `work.tb_bitcoin_hash` after compilation. The supplied testbench expects a working controller before it can finish.
2. Open `quartus/bitcoin_hash.qpf` for synthesis after implementing the controller and datapath. The project selects Arria II GX EP2AGX45DF29I5.
3. Use the verified [Part I SHA datapath](../sha256/rtl/simplified_sha256.sv) as the baseline for compression and SHA optimization.

## Implementation milestones

- Read the 19 header words starting at message_addr. Compute the first block once and retain its eight-word intermediate hash.
- Implement serial double hashing for nonces 0 through 15. Continue the first hash from the intermediate state and initialize the second SHA with the standard constants. Write one final H0 per nonce at output_addr through output_addr + 15.
- Verify all 16 outputs with the supplied testbench. Compare serial and parallel architectures and evaluate SHA optimization using measured cycles, Fmax, area and area-delay.
- Check zero block-memory bits, no inferred latches or megafunctions, and clk as the only clock with mem_clk driven by clk. Capture the Slow 900 mV 100 C Fmax.

## Submission evidence

Handout pp. 28–31 specify RTL and testbenches, passing simulation transcripts and waveforms, fitter and static timing reports for both SHA and Bitcoin hashing, and separate completed summary workbooks. Include the Bitcoin resource and timing screenshots in the report. Keep filled student information in the private submission package.
