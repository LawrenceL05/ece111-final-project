module tb_shared_midstate;
    tb_bitcoin_hash course();
    wire [255:0] expected = {course.fh0, course.fh1, course.fh2, course.fh3,
                             course.fh4, course.fh5, course.fh6, course.fh7};
    initial begin
        repeat (200) begin
            @(negedge course.clk);
            if (course.mem_we) $fatal(1, "Unexpected SRAM write");
            if (course.bitcoin_hash_inst.state == course.bitcoin_hash_inst.MIDSTATE_READY) begin
                for (int i = 0; i < 8; i++)
                    if (course.bitcoin_hash_inst.midstate[i] !== expected[255-32*i -: 32])
                        $fatal(1, "Midstate mismatch at word %0d", i);
                for (int i = 0; i < 3; i++)
                    if (course.bitcoin_hash_inst.header_tail[i] !== course.dpsram_tb[16+i])
                        $fatal(1, "Header tail mismatch at word %0d", 16+i);
                $display("PASS: shared midstate %h and all three tail words", expected);
                $finish;
            end
        end
        $fatal(1, "Timed out waiting for shared midstate");
    end
endmodule
