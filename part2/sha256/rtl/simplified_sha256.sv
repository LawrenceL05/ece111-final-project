module simplified_sha256 #(parameter integer NUM_OF_WORDS = 20)(
 input logic  clk, reset_n, start,
 input logic  [15:0] message_addr, output_addr,
 output logic done, mem_clk, mem_we,
 output logic [15:0] mem_addr,
 output logic [31:0] mem_write_data,
 input logic [31:0] mem_read_data);

parameter int k[0:63] = '{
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
    logic [31:0] s0, s1; // internal signals
begin
    s0 = rightrotate(w1, 7) ^ rightrotate(w1, 18) ^ (w1 >> 3);       // sigma0 uses a right SHIFT at the end, not a rotate
    s1 = rightrotate(w14, 17) ^ rightrotate(w14, 19) ^ (w14 >> 10);  // sigma1 also ends with a right SHIFT
    word_expansion = w0 + s0 + w9 + s1;
end
endfunction

localparam logic [31:0] IV[8] = '{
    32'h6a09e667, 32'hbb67ae85, 32'h3c6ef372, 32'ha54ff53a,
    32'h510e527f, 32'h9b05688c, 32'h1f83d9ab, 32'h5be0cd19
};
localparam int LAST_BLOCK = (NUM_OF_WORDS + 2) / 16;
localparam int BLOCK_WIDTH = LAST_BLOCK == 0 ? 1 : $clog2(LAST_BLOCK + 1);
localparam logic [63:0] BIT_LENGTH = 64'(NUM_OF_WORDS) * 32;

typedef enum logic [2:0] {IDLE, READ_WAIT, CAPTURE, PAD, PRIME, ROUND, ACCUMULATE, WRITE} state_t;
state_t state;
logic [BLOCK_WIDTH-1:0] block_index;
logic [3:0] slot;
logic [5:0] round_index;
logic [15:0] read_addr, write_addr;
logic [31:0] w[16], digest[8];
logic [31:0] a,b,c,d,e,f,g,h;
logic [31:0] round_prefix, sigma_a, sigma_e, choose_e, majority_a, t1;

assign sigma_a = rightrotate(a,2) ^ rightrotate(a,13) ^ rightrotate(a,22);
assign sigma_e = rightrotate(e,6) ^ rightrotate(e,11) ^ rightrotate(e,25);
assign choose_e = (e & f) ^ (~e & g);
assign majority_a = (a & b) ^ (a & c) ^ (b & c);
assign t1 = round_prefix + sigma_e + choose_e;

assign mem_clk = clk;
assign done = state == IDLE;
assign mem_we = state == WRITE;
assign mem_addr = mem_we ? write_addr : read_addr;
assign mem_write_data = digest[slot[2:0]];

always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
        state <= IDLE;
    end else case (state)
        IDLE: if (start) begin
            read_addr <= message_addr;
            write_addr <= output_addr;
            block_index <= '0;
            slot <= '0;
            for (int n = 0; n < 8; n++) digest[n] <= IV[n];
            state <= NUM_OF_WORDS == 0 ? PAD : READ_WAIT;
        end

        READ_WAIT: state <= CAPTURE;

        CAPTURE: begin
            w[slot] <= mem_read_data;
            read_addr <= read_addr + 1'b1;
            slot <= slot + 1'b1;
            if (slot == 15 || (block_index == NUM_OF_WORDS / 16 &&
                               slot + 1 == NUM_OF_WORDS % 16))
                state <= PAD;
            else
                state <= READ_WAIT;
        end

        PAD: begin
            for (int n = 0; n < 16; n++) begin
                if (block_index == LAST_BLOCK && n == 15)
                    w[n] <= BIT_LENGTH[31:0];
                else if (block_index == LAST_BLOCK && n == 14)
                    w[n] <= BIT_LENGTH[63:32];
                else if (block_index == NUM_OF_WORDS / 16 && n == NUM_OF_WORDS % 16)
                    w[n] <= 32'h80000000;
                else if (block_index > NUM_OF_WORDS / 16 ||
                         (block_index == NUM_OF_WORDS / 16 && n > NUM_OF_WORDS % 16))
                    w[n] <= '0;
            end
            state <= PRIME;
        end

        PRIME: begin
            {a,b,c,d,e,f,g,h} <= {digest[0],digest[1],digest[2],digest[3],
                                  digest[4],digest[5],digest[6],digest[7]};
            round_prefix <= digest[7] + k[0] + w[0];
            round_index <= '0;
            state <= ROUND;
        end

        ROUND: begin
            {a,b,c,d,e,f,g,h} <= {t1 + sigma_a + majority_a, a,b,c, d + t1, e,f,g};
            // Next round's H is this round's G, and its schedule word is already in w[1].
            round_prefix <= g + k[round_index + 6'd1] + w[1];
            for (int n = 0; n < 15; n++) w[n] <= w[n+1];
            w[15] <= word_expansion(w[0],w[1],w[9],w[14]);
            round_index <= round_index + 1'b1;
            if (round_index == 63) state <= ACCUMULATE;
        end

        ACCUMULATE: begin
            digest[0] <= digest[0] + a;
            digest[1] <= digest[1] + b;
            digest[2] <= digest[2] + c;
            digest[3] <= digest[3] + d;
            digest[4] <= digest[4] + e;
            digest[5] <= digest[5] + f;
            digest[6] <= digest[6] + g;
            digest[7] <= digest[7] + h;
            slot <= '0;
            if (block_index == LAST_BLOCK)
                state <= WRITE;
            else begin
                block_index <= block_index + 1'b1;
                if (block_index < NUM_OF_WORDS / 16 &&
                    (block_index + 1 < NUM_OF_WORDS / 16 || NUM_OF_WORDS % 16 != 0))
                    state <= READ_WAIT;
                else
                    state <= PAD;
            end
        end

        WRITE: begin
            write_addr <= write_addr + 1'b1;
            slot <= slot + 1'b1;
            if (slot == 7) state <= IDLE;
        end
        default: state <= IDLE;
    endcase
end
endmodule
