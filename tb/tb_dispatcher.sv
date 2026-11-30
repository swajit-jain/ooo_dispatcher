// tb_dispatcher.sv
module tb_dispatcher;

    logic        clk, rst;
    logic [15:0] task_in;
    logic        enqueue;
    logic        pe1_done, pe2_done;
    logic [15:0] pe1_task, pe2_task;
    logic        pe1_start, pe2_start;
    logic        stall, full;

    // Clock
    initial clk = 0;
    always #5 clk = ~clk;

    // Instantiate dispatcher
    dispatcher u_dut (
        .clk      (clk),
        .rst      (rst),
        .task_in  (task_in),
        .enqueue  (enqueue),
        .pe1_done (pe1_done),
        .pe2_done (pe2_done),
        .pe1_task (pe1_task),
        .pe2_task (pe2_task),
        .pe1_start(pe1_start),
        .pe2_start(pe2_start),
        .stall    (stall),
        .full     (full)
    );

    // Instantiate the PE1/PE2 models
    pe1 u_pe1 (
        .clk      (clk),
        .rst      (rst),
        .pe1_start(pe1_start),
        .pe1_task (pe1_task),
        .pe1_done (pe1_done)
    );

    pe2 u_pe2 (
        .clk      (clk),
        .rst      (rst),
        .pe2_start(pe2_start),
        .pe2_task (pe2_task),
        .pe2_done (pe2_done)
    );

    // Waveform dump
    initial begin
        $dumpfile("tb_dispatcher.vcd");
        $dumpvars(0, tb_dispatcher);
    end

    // Stimulus
    // 16-bit descriptor: [15:12]=own_gen [11:8]=dep_gen [7:5]=task_id [4]=engine [3:1]=dep_id [0]=has_dep
    // All generations = 0 since this is the first run
    initial begin
        rst     = 1;
        enqueue = 0;
        task_in = 16'b0;
        repeat(4) @(posedge clk);
        rst = 0;
        @(posedge clk);

        // Task 0: PE1, no dependency, own_gen=0, dep_gen=0
        // [15:12]=0000 [11:8]=0000 [7:5]=000 [4]=0 [3:1]=000 [0]=0
        task_in = 16'b0000_0000_0000_0000;
        enqueue = 1; @(posedge clk);

        // Task 1: PE2, no dependency, own_gen=0, dep_gen=0
        // [15:12]=0000 [11:8]=0000 [7:5]=001 [4]=1 [3:1]=000 [0]=0
        task_in = 16'b0000_0000_0011_0000;
        enqueue = 1; @(posedge clk);

        // Task 2: PE1, depends on Task 0 (dep_id=000, dep_gen=0), own_gen=0
        // [15:12]=0000 [11:8]=0000 [7:5]=010 [4]=0 [3:1]=000 [0]=1
        task_in = 16'b0000_0000_0100_0001;
        enqueue = 1; @(posedge clk);

        // Task 3: PE2, depends on Task 1 (dep_id=001, dep_gen=0), own_gen=0
        // [15:12]=0000 [11:8]=0000 [7:5]=011 [4]=1 [3:1]=001 [0]=1
        task_in = 16'b0000_0000_0111_0011;
        enqueue = 1; @(posedge clk);

        // Task 4: PE1, no dependency, own_gen=0, dep_gen=0
        // [15:12]=0000 [11:8]=0000 [7:5]=100 [4]=0 [3:1]=000 [0]=0
        task_in = 16'b0000_0000_1000_0000;
        enqueue = 1; @(posedge clk);

        // Task 5: PE2, no dependency, own_gen=0, dep_gen=0
        // [15:12]=0000 [11:8]=0000 [7:5]=101 [4]=1 [3:1]=000 [0]=0
        task_in = 16'b0000_0000_1011_0000;
        enqueue = 1; @(posedge clk);

        enqueue = 0;
        task_in = 16'b0;
        repeat(100) @(posedge clk);

        $display("Simulation complete.");
        $finish;
    end

    // Monitor -> prints on meaningful events
    always @(posedge clk) begin
        
            $display("--- T=%0t ---", $time);
            $display("  count=%0d | empty=%0b | full=%0b",
                     u_dut.u_queue.count,
                     u_dut.u_queue.empty,
                     u_dut.u_queue.full);
            $display("  task_in=%016b",
                     u_dut.task_in);
            $display("  ready_1=%0b  ready_2=%0b | pe1_busy=%0b  pe2_busy=%0b",
                     u_dut.ready_1, u_dut.ready_2,
                     u_dut.pe1_busy, u_dut.pe2_busy);
            $display("  done_flags=%08b  done_gen=%032b",
                     u_dut.u_eng.done_flags,
                     u_dut.u_eng.done_gen);
            $display("  d1_pe1=%0b  d1_pe2=%0b  d2_pe1=%0b  d2_pe2=%0b",
                     u_dut.dispatch_task1_to_pe1,
                     u_dut.dispatch_task1_to_pe2,
                     u_dut.dispatch_task2_to_pe1,
                     u_dut.dispatch_task2_to_pe2);
            $display("  dequeue_1=%0b  dequeue_2=%0b",
                     u_dut.dequeue_1,
                     u_dut.dequeue_2);
            $display("  pe1_start=%0b  pe2_start=%0b  stall=%0b",
                     pe1_start, pe2_start, stall);
            $display("");
       
    end

endmodule
