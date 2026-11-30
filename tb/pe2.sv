// pe2.sv
module pe2 (
    input  logic       clk,
    input  logic       rst,
    input  logic       pe2_start,
    input  logic [15:0] pe2_task,
    output logic       pe2_done
);

    logic [3:0] countdown;
    logic       running;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            countdown <= '0;
            running   <= 1'b0;
            pe2_done  <= 1'b0;
        end else begin
            pe2_done <= 1'b0;

            if (pe2_start && !running) begin
                countdown <= $urandom_range(2, 10);
                running   <= 1'b1;
            end else if (running) begin
                if (countdown == 1) begin
                    pe2_done <= 1'b1;
                    running  <= 1'b0;
                end else begin
                    countdown <= countdown - 1;
                end
            end
        end
    end

endmodule
