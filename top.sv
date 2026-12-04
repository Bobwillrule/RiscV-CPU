module top (
    input logic MAX10_CLK1_50,
    input  logic [1:0]  KEY,
    input  logic [9:0]  SW,
    output logic [9:0]  LEDR,
	 output logic [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output logic [31:0] WriteData, DataAdr,
    output logic        MemWrite
);
	 logic clk;
	 assign clk = MAX10_CLK1_50;
	 
	 logic [31:0] HEX3HEX0;
logic [15:0] HEX5HEX4;

assign {HEX3, HEX2, HEX1, HEX0} = ~HEX3HEX0;



assign {HEX5, HEX4}             = ~HEX5HEX4;


    logic reset, ram_selected;
    logic [31:0] PC, Instr, ReadData, RamReadData;

    assign reset = ~KEY[0];
    assign ram_selected = (DataAdr < 32'h00000100);

    riscvsingle cpu(clk, reset, PC, Instr, MemWrite,
                    DataAdr, WriteData, ReadData);
    imem instructions(PC, Instr);
    dmem data(clk, MemWrite && ram_selected, DataAdr,
              WriteData, RamReadData);


    assign ReadData = (DataAdr == 32'hFF200040)
                    ? {22'b0, SW} : RamReadData;

    always_ff @(posedge clk) begin
	 
	 
	 
        if (reset) begin
           LEDR     <= '0;
            HEX3HEX0 <= '0;
            HEX5HEX4 <= '0;
        end else if (MemWrite) begin
            case (DataAdr)
                32'hFF200000: LEDR     <= WriteData[9:0];
					 
					 
					 
					 
                32'hFF200020: HEX3HEX0 <= WriteData;
                32'hFF200030: HEX5HEX4 <= WriteData[15:0];
					 
					 
                default: begin end
            endcase
        end
    end
endmodule

module riscvsingle (
    input  logic        clk, reset,
    output logic [31:0] PC,
    input  logic [31:0] Instr,
    output logic        MemWrite,
    output logic [31:0] ALUResult, WriteData,
    input  logic [31:0] ReadData
);
    logic ALUSrc, RegWrite, Jump, Zero, PCSrc;
    logic [1:0] ResultSrc, ImmSrc;
    logic [2:0] ALUControl;

    controller control(Instr[6:0], Instr[14:12], Instr[30], Zero,
                       ResultSrc, MemWrite, PCSrc, ALUSrc, RegWrite,
                       Jump, ImmSrc, ALUControl);
    datapath dp(clk, reset, ResultSrc, PCSrc, ALUSrc, RegWrite,
                ImmSrc, ALUControl, Zero, PC, Instr,
                ALUResult, WriteData, ReadData);
endmodule

module controller (
    input  logic [6:0] op,
    input  logic [2:0] funct3,
    input  logic       funct7b5, Zero,
    output logic [1:0] ResultSrc,
    output logic       MemWrite, PCSrc, ALUSrc, RegWrite, Jump,
    output logic [1:0] ImmSrc,
    output logic [2:0] ALUControl
);
    logic Branch;
    logic [1:0] ALUOp;

    maindec main_decoder(op, ResultSrc, MemWrite, Branch, ALUSrc,
                         RegWrite, Jump, ImmSrc, ALUOp);
    aludec alu_decoder(op[5], funct3, funct7b5, ALUOp, ALUControl);
    assign PCSrc = Jump | (Branch & Zero);
endmodule

module maindec (
    input  logic [6:0] op,
    output logic [1:0] ResultSrc,
    output logic       MemWrite, Branch, ALUSrc, RegWrite, Jump,
    output logic [1:0] ImmSrc, ALUOp
);
    always_comb begin
        // Default to advancing the PC without writing any state.
        ResultSrc = 2'b00;
        MemWrite = 1'b0;
        Branch = 1'b0;
        ALUSrc = 1'b0;
        RegWrite = 1'b0;
        Jump = 1'b0;
        ImmSrc = 2'b00;
        ALUOp = 2'b00;

        case (op)
            7'b0000011: begin // lw
                RegWrite = 1'b1;
                ALUSrc = 1'b1;
                ResultSrc = 2'b01;
            end
            7'b0100011: begin // sw
                MemWrite = 1'b1;
                ALUSrc = 1'b1;
                ImmSrc = 2'b01;
            end
            7'b0110011: begin // Register-register ALU
                RegWrite = 1'b1;
                ALUOp = 2'b10;
            end
            7'b0010011: begin // Register-immediate ALU
                RegWrite = 1'b1;
                ALUSrc = 1'b1;
                ALUOp = 2'b10;
            end
            7'b1100011: begin // beq
                Branch = 1'b1;
                ImmSrc = 2'b10;
                ALUOp = 2'b01;
            end
            7'b1101111: begin // jal
                RegWrite = 1'b1;
                Jump = 1'b1;
                ImmSrc = 2'b11;
                ResultSrc = 2'b10;
            end
            default: begin end
        endcase
    end
endmodule

module aludec (
    input  logic       opb5,
    input  logic [2:0] funct3,
    input  logic       funct7b5,
    input  logic [1:0] ALUOp,
    output logic [2:0] ALUControl
);
    logic RtypeSub;

    assign RtypeSub = funct7b5 & opb5;

    always_comb begin
        case (ALUOp)
            2'b00: ALUControl = 3'b000;
            2'b01: ALUControl = 3'b001;
            default: begin
                case (funct3)
                    3'b000: ALUControl = RtypeSub ? 3'b001 : 3'b000;
                    3'b010: ALUControl = 3'b101;
                    3'b110: ALUControl = 3'b011;
                    3'b111: ALUControl = 3'b010;
                    default: ALUControl = 3'bxxx;
                endcase
            end
        endcase
    end
endmodule

module datapath (
    input  logic        clk, reset,
    input  logic [1:0]  ResultSrc,
    input  logic        PCSrc, ALUSrc, RegWrite,
    input  logic [1:0]  ImmSrc,
    input  logic [2:0]  ALUControl,
    output logic        Zero,
    output logic [31:0] PC,
    input  logic [31:0] Instr,
    output logic [31:0] ALUResult, WriteData,
    input  logic [31:0] ReadData
);
    logic [31:0] PCNext, PCPlus4, PCTarget;
    logic [31:0] ImmExt, SrcA, SrcB, Result;

    flopr #(32) pcreg(clk, reset, PCNext, PC);
    adder pcadd4(PC, 32'd4, PCPlus4);
    adder pcaddbranch(PC, ImmExt, PCTarget);
    mux2 #(32) pcmux(PCPlus4, PCTarget, PCSrc, PCNext);

    regfile rf(clk, RegWrite, Instr[19:15], Instr[24:20],
               Instr[11:7], Result, SrcA, WriteData);
    extend ext(Instr[31:7], ImmSrc, ImmExt);

    mux2 #(32) srcbmux(WriteData, ImmExt, ALUSrc, SrcB);
    alu execution_alu(SrcA, SrcB, ALUControl, ALUResult, Zero);
    mux3 #(32) resultmux(ALUResult, ReadData, PCPlus4, ResultSrc, Result);
endmodule

module regfile (
    input  logic        clk, write_enable,
    input  logic [4:0]  rs1, rs2, rd,
    input  logic [31:0] write_data,
    output logic [31:0] read_data1, read_data2
);
    logic [31:0] registers [0:31];

    always_ff @(posedge clk)
        if (write_enable && rd != 5'd0)
            registers[rd] <= write_data;

    assign read_data1 = (rs1 == 5'd0) ? 32'd0 : registers[rs1];
    assign read_data2 = (rs2 == 5'd0) ? 32'd0 : registers[rs2];
endmodule

module alu (
    input  logic [31:0] a, b,
    input  logic [2:0]  control,
    output logic [31:0] result,
    output logic        zero
);
    always_comb begin
        case (control)
            3'b000: result = a + b;
            3'b001: result = a - b;
            3'b010: result = a & b;
            3'b011: result = a | b;
            3'b101: result = {31'b0, ($signed(a) < $signed(b))};
            default: result = 32'bx;
        endcase
    end

    assign zero = (result == 32'd0);
endmodule

module adder (
    input  logic [31:0] a, b,
    output logic [31:0] y
);
    assign y = a + b;
endmodule

module extend (
    input  logic [31:7] instr,
    input  logic [1:0]  immsrc,
    output logic [31:0] immext
);
    always_comb begin
        case (immsrc)
            2'b00: immext = {{20{instr[31]}}, instr[31:20]};
            2'b01: immext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            2'b10: immext = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
            2'b11: immext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
            default: immext = 32'bx;
        endcase
    end
endmodule

module flopr #(parameter WIDTH = 8) (
    input  logic             clk, reset,
    input  logic [WIDTH-1:0] d,
    output logic [WIDTH-1:0] q
);
    always_ff @(posedge clk or posedge reset)
        if (reset) q <= '0;
        else       q <= d;
endmodule

module flopenr #(parameter WIDTH = 8) (
    input  logic             clk, reset, en,
    input  logic [WIDTH-1:0] d,
    output logic [WIDTH-1:0] q
);
    always_ff @(posedge clk or posedge reset)
        if (reset)   q <= '0;
        else if (en) q <= d;
endmodule

module mux2 #(parameter WIDTH = 8) (
    input  logic [WIDTH-1:0] d0, d1,
    input  logic             s,
    output logic [WIDTH-1:0] y
);
    assign y = s ? d1 : d0;
endmodule

module mux3 #(parameter WIDTH = 8) (
    input  logic [WIDTH-1:0] d0, d1, d2,
    input  logic [1:0]       s,
    output logic [WIDTH-1:0] y
);
    assign y = s[1] ? d2 : (s[0] ? d1 : d0);
endmodule

module imem (
    input  logic [31:0] a,
    output logic [31:0] rd
);
    logic [31:0] RAM [0:63];

  initial $readmemh("imem.txt", RAM);

    assign rd = RAM[a[31:2]];
endmodule

module dmem (
    input  logic        clk, we,
    input  logic [31:0] a, wd,
    output logic [31:0] rd
);
    logic [31:0] RAM [0:63];

    assign rd = RAM[a[31:2]];
  	initial $readmemh("dmem.txt", RAM);

    always_ff @(posedge clk)
        if (we)
            RAM[a[31:2]] <= wd;
endmodule

