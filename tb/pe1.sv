// pe1.sv
module pe1 (
    input  logic       clk,
    input  logic       rst,
    input  logic       pe1_start,
    input  logic [15:0] pe1_task,
    output logic       pe1_done
);

    logic [3:0] countdown;
    logic       running;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            countdown <= '0;
            running   <= 1'b0;
            pe1_done  <= 1'b0;
        end else begin
            pe1_done <= 1'b0;

            if (pe1_start && !running) begin
                // Random wait between 2 and 10 cycles
                countdown <= $urandom_range(2, 10);
                running   <= 1'b1;
            end else if (running) begin
                if (countdown == 1) begin
                    pe1_done <= 1'b1;
                    running  <= 1'b0;
                end else begin
                    countdown <= countdown - 1;
                end
            end
        end
    end

endmodule
