module bitcoin_hash (input logic        clk, reset_n, start,
                     input logic [15:0] message_addr, output_addr,
                    output logic        done, mem_clk, mem_we,
                    output logic [15:0] mem_addr,
                    output logic [31:0] mem_write_data,
                     input logic [31:0] mem_read_data);

parameter num_nonces = 16;

typedef enum logic [3:0] {
    IDLE, READ_WAIT, READ_CAPTURE, HEADER_READY,
    COMPRESS, SAVE_MIDSTATE, MIDSTATE_READY, LOAD_DIGEST, WRITE_H0
} state_t;

state_t state;
logic [5:0] round_index;

logic [31:0] midstate [0:7];
localparam logic [31:0] IV [0:7] = '{
    32'h6a09e667, 32'hbb67ae85, 32'h3c6ef372, 32'ha54ff53a,
    32'h510e527f, 32'h9b05688c, 32'h1f83d9ab, 32'h5be0cd19
};
logic [4:0] word_index;

logic [31:0] header_tail [0:2];
localparam int NONCE_WIDTH = num_nonces > 1 ? $clog2(num_nonces) : 1;
logic [NONCE_WIDTH-1:0] nonce;
localparam int LANES = num_nonces < 8 ? num_nonces : 8;
localparam int LANE_WIDTH = LANES > 1 ? $clog2(LANES) : 1;
logic [LANE_WIDTH-1:0] write_lane;
logic [31:0] result [LANES];
logic [15:0] write_addr;
state_t after_compress;

parameter int k[64] = '{
    32'h428a2f98,32'h71374491,32'hb5c0fbcf,32'he9b5dba5,32'h3956c25b,32'h59f111f1,32'h923f82a4,32'hab1c5ed5,
    32'hd807aa98,32'h12835b01,32'h243185be,32'h550c7dc3,32'h72be5d74,32'h80deb1fe,32'h9bdc06a7,32'hc19bf174,
    32'he49b69c1,32'hefbe4786,32'h0fc19dc6,32'h240ca1cc,32'h2de92c6f,32'h4a7484aa,32'h5cb0a9dc,32'h76f988da,
    32'h983e5152,32'ha831c66d,32'hb00327c8,32'hbf597fc7,32'hc6e00bf3,32'hd5a79147,32'h06ca6351,32'h14292967,
    32'h27b70a85,32'h2e1b2138,32'h4d2c6dfc,32'h53380d13,32'h650a7354,32'h766a0abb,32'h81c2c92e,32'h92722c85,
    32'ha2bfe8a1,32'ha81a664b,32'hc24b8b70,32'hc76c51a3,32'hd192e819,32'hd6990624,32'hf40e3585,32'h106aa070,
    32'h19a4c116,32'h1e376c08,32'h2748774c,32'h34b0bcb5,32'h391c0cb3,32'h4ed8aa4a,32'h5b9cca4f,32'h682e6ff3,
    32'h748f82ee,32'h78a5636f,32'h84c87814,32'h8cc70208,32'h90befffa,32'ha4506ceb,32'hbef9a3f7,32'hc67178f2
};

function logic [31:0] rightrotate(input logic [31:0] x,
                                  input logic [ 7:0] r);
   rightrotate = (x >> r) | (x << (32 - r));
endfunction

function logic [31:0] word_expansion(input logic [31:0] w0, w1, w9, w14);
    logic [31:0] s0, s1;
begin
    s0 = rightrotate(w1, 7) ^ rightrotate(w1, 18) ^ (w1 >> 3);
    s1 = rightrotate(w14, 17) ^ rightrotate(w14, 19) ^ (w14 >> 10);
    word_expansion = w0 + s0 + w9 + s1;
end
endfunction

function logic [255:0] sha256_op(input logic [31:0] a, b, c, d, e, f, g, h, w,
                                 input logic [7:0] t);
    logic [31:0] S1, S0, ch, maj, t1, t2;
begin
    S1 = rightrotate(e, 6) ^ rightrotate(e, 11) ^ rightrotate(e, 25);
    ch = (e & f) ^ ((~e) & g);
    t1 = h + S1 + ch + k[t] + w;
    S0 = rightrotate(a, 2) ^ rightrotate(a, 13) ^ rightrotate(a, 22);
    maj = (a & b) ^ (a & c) ^ (b & c);
    t2 = S0 + maj;
    sha256_op = {t1 + t2, a, b, c, d + t1, e, f, g};
end
endfunction

assign mem_clk        = clk;
assign mem_we         = (state == WRITE_H0);
assign mem_write_data = result[write_lane];
assign done           = (state == IDLE);


// All lanes advance in lockstep. Lane zero also computes the shared first block.
genvar lane;
generate
for (lane = 0; lane < LANES; lane++) begin : hash_lane
    logic [31:0] schedule [0:15];
    logic [31:0] a, b, c, d, e, f, g, h;
    assign result[lane] = IV[0] + a;

    always_ff @(posedge clk) begin
        case (state)
            READ_CAPTURE: if (lane == 0 && word_index < 16)
                schedule[word_index[3:0]] <= mem_read_data;
            HEADER_READY: if (lane == 0)
                {a,b,c,d,e,f,g,h} <= {IV[0],IV[1],IV[2],IV[3],IV[4],IV[5],IV[6],IV[7]};
            COMPRESS: begin
                {a,b,c,d,e,f,g,h} <= sha256_op(a,b,c,d,e,f,g,h,schedule[0],{2'b0,round_index});
                for (int i = 0; i < 15; i++)
                    schedule[i] <= schedule[i+1];
                schedule[15] <= word_expansion(schedule[0],schedule[1],schedule[9],schedule[14]);
            end
            MIDSTATE_READY: begin
                for (int i = 0; i < 3; i++)
                    schedule[i] <= header_tail[i];
                schedule[3] <= 32'(nonce) + lane;
                schedule[4] <= 32'h80000000;
                for (int i = 5; i < 15; i++)
                    schedule[i] <= '0;
                schedule[15] <= 32'd640;
                {a,b,c,d,e,f,g,h} <= {midstate[0],midstate[1],midstate[2],midstate[3],
                                       midstate[4],midstate[5],midstate[6],midstate[7]};
            end
            LOAD_DIGEST: begin
                schedule[0] <= midstate[0] + a;
                schedule[1] <= midstate[1] + b;
                schedule[2] <= midstate[2] + c;
                schedule[3] <= midstate[3] + d;
                schedule[4] <= midstate[4] + e;
                schedule[5] <= midstate[5] + f;
                schedule[6] <= midstate[6] + g;
                schedule[7] <= midstate[7] + h;
                schedule[8] <= 32'h80000000;
                for (int i = 9; i < 15; i++)
                    schedule[i] <= '0;
                schedule[15] <= 32'd256;
                {a,b,c,d,e,f,g,h} <= {IV[0],IV[1],IV[2],IV[3],IV[4],IV[5],IV[6],IV[7]};
            end
        endcase
    end

    if (lane == 0) begin
        always_ff @(posedge clk) begin
            if (state == SAVE_MIDSTATE) begin
                midstate[0] <= IV[0] + a;
                midstate[1] <= IV[1] + b;
                midstate[2] <= IV[2] + c;
                midstate[3] <= IV[3] + d;
                midstate[4] <= IV[4] + e;
                midstate[5] <= IV[5] + f;
                midstate[6] <= IV[6] + g;
                midstate[7] <= IV[7] + h;
            end
        end
    end
end
endgenerate

always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
        state      <= IDLE;
        word_index <= 5'd0;
        mem_addr   <= 16'd0;
    end else begin
        case (state)
            IDLE: begin
                if (start) begin
                    mem_addr   <= message_addr;
                    write_addr <= output_addr;
                    nonce      <= '0;
                    write_lane <= '0;
                    word_index <= 5'd0;
                    state      <= READ_WAIT;
                end
            end

            READ_WAIT: state <= READ_CAPTURE;

            READ_CAPTURE: begin
                if (word_index >= 5'd16)
                    header_tail[word_index - 5'd16] <= mem_read_data;

                if (word_index == 5'd18) begin
                    state <= HEADER_READY;
                end else begin
                    mem_addr   <= mem_addr + 16'd1;
                    word_index <= word_index + 5'd1;
                    state      <= READ_WAIT;
                end
            end

            HEADER_READY: begin
                round_index <= 6'd0;
                after_compress <= SAVE_MIDSTATE;
                state <= COMPRESS;
            end

            COMPRESS: begin
                if (round_index == 63)
                    state <= after_compress;
                else
                    round_index <= round_index + 1'b1;
            end

            SAVE_MIDSTATE: begin
                state <= MIDSTATE_READY;
            end

            MIDSTATE_READY: begin
                round_index <= '0;
                after_compress <= LOAD_DIGEST;
                state <= COMPRESS;
            end

            LOAD_DIGEST: begin
                round_index <= '0;
                after_compress <= WRITE_H0;
                mem_addr <= write_addr;
                state <= COMPRESS;
            end

            WRITE_H0: begin
                write_addr <= write_addr + 1'b1;
                mem_addr <= write_addr + 1'b1;
                if (32'(nonce) + 32'(write_lane) == num_nonces - 1)
                    state <= IDLE;
                else if (write_lane == LANE_WIDTH'(LANES - 1)) begin
                    nonce <= nonce + NONCE_WIDTH'(LANES);
                    write_lane <= '0;
                    state <= MIDSTATE_READY;
                end else
                    write_lane <= write_lane + 1'b1;
            end
            default: state <= IDLE;
        endcase
    end
end

endmodule
