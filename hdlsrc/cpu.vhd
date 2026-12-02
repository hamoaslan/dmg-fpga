
-- Company: 
-- Engineer: 
-- 
-- Create Date: 10/14/2026 07:04:02 PM
-- Design Name: 
-- Module Name: cpu - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.gb_pkg.all;

entity cpu is
    Port (
        CLK_SYS : in std_logic;
        CE_GB : in std_logic;
        RST : in std_logic;
        addr_bus : out std_logic_vector(15 downto 0);
        data_bus_in : in std_logic_vector(7 downto 0);
        data_bus_out : out std_logic_vector(7 downto 0);
        RD_EN : out std_logic := '0';
        WR_EN : out std_logic := '0'
        );
end cpu;

architecture Behavioral of cpu is

-------------------------------------------
-- REGISTER FILE
-------------------------------------------
signal reg_IE: std_logic_vector(7 downto 0) := (others => '0');
signal reg_IR: std_logic_vector(7 downto 0) := (others => '0');
signal reg_F: std_logic_vector(7 downto 0) := (others => '0');

-- Register coding: 0=B, 1=C, 2=D, 3=E, 4=H, 5=L, 6=(HL)/none, 7=A
type reg_array_type is array (0 to 7) of std_logic_vector(7 downto 0);
signal regs: reg_array_type := (others => (others => '0'));

alias reg_B : std_logic_vector(7 downto 0) is regs(0);
alias reg_C : std_logic_vector(7 downto 0) is regs(1);
alias reg_D : std_logic_vector(7 downto 0) is regs(2);
alias reg_E : std_logic_vector(7 downto 0) is regs(3);
alias reg_H : std_logic_vector(7 downto 0) is regs(4);
alias reg_L : std_logic_vector(7 downto 0) is regs(5);
alias reg_A : std_logic_vector(7 downto 0) is regs(7);


signal reg_SP: std_logic_vector(15 downto 0) := (others => '0');
signal reg_PC: std_logic_vector(15 downto 0) := (others => '0');

signal reg_Z: std_logic_vector(7 downto 0) := (others => '0');
signal reg_W: std_logic_vector(7 downto 0) := (others => '0');

-------------------------------------------
-- ALU
-------------------------------------------
component alu
    port (
        data_in1 : in std_logic_vector(7 downto 0);
        data_in2 : in std_logic_vector(7 downto 0);
        op : in alu_op_type;
        bit_sel : in std_logic_vector(2 downto 0); 
        flags_in : in std_logic_vector(3 downto 0);
        data_out : out std_logic_vector(7 downto 0);
        flags_out : out std_logic_vector(3 downto 0)   
    );
end component;

signal alu_data_in1 : std_logic_vector(7 downto 0) := (others => '0');
signal alu_data_in2 : std_logic_vector(7 downto 0) := (others => '0');
signal alu_op : alu_op_type := ALU_NOP;
signal alu_bit_sel : std_logic_vector(2 downto 0) := (others => '0');
signal alu_flags_in : std_logic_vector(3 downto 0) := (others => '0');
signal alu_data_out : std_logic_vector(7 downto 0) := (others => '0');
signal alu_flags_out : std_logic_vector(3 downto 0) := (others => '0');

-------------------------------------------
-- INSTRUTION DECODE
-------------------------------------------
component cpu_decode
    port(
        reg_IR : in std_logic_vector(7 downto 0);
        cb_prefix : in  std_logic;
        PATTERN : out PATTERN_TYPE
    );    
end component;

signal PATTERN : PATTERN_TYPE;
signal cb_prefix : std_logic := '0';

-- IR(xxyy yzzz) / IR(00pp q000)
alias op_x : std_logic_vector(1 downto 0) is reg_IR(7 downto 6);
alias op_y : std_logic_vector(2 downto 0) is reg_IR(5 downto 3);
alias op_z : std_logic_vector(2 downto 0) is reg_IR(2 downto 0);
alias op_p : std_logic_vector(1 downto 0) is reg_IR(5 downto 4);
alias op_q : std_logic is reg_IR(3);

-------------------------------------------
-- STATE MACHINE (FSM)
-------------------------------------------
signal m_cycle_count: unsigned(1 downto 0) := (others => '0');

type STATE_TYPE is (
    IDLE,
    FETCH,
    EXEC1,
    EXEC2,
    EXEC3,
    EXEC4,
    EXEC5,
    EXEC6
);
signal STATE : STATE_TYPE := IDLE;

-------------------------------------------
-- 
-------------------------------------------
signal do_fetch : std_logic := '0';
signal rr_temp : unsigned(15 downto 0) := (others => '0');
signal cc : std_logic := '0';

begin

my_alu : alu
    port map(
        data_in1 => alu_data_in1,
        data_in2 => alu_data_in2,
        op => alu_op,
        bit_sel => alu_bit_sel,
        flags_in => alu_flags_in,
        flags_out => alu_flags_out,
        data_out => alu_data_out
    );

my_cpu_decode : cpu_decode 
    port map(
        reg_IR => reg_IR,
        cb_prefix => cb_prefix,
        PATTERN => PATTERN
    );

fetch_proc : process (STATE, PATTERN, cc)
begin
    do_fetch <= '0';
    case STATE is
        when FETCH => do_fetch <= '1';
        when EXEC1 => 
            case PATTERN is
                when P_NOP | P_LD_R_R | P_ALU_R | P_INC_R | P_DEC_R | P_CB | P_ACC_MISC | P_DI | P_EI | P_CB_R => do_fetch <= '1';
                when others => null;
            end case;
        when EXEC2 =>
            case PATTERN is
                when P_LD_R_N | P_ALU_N | P_ALU_HL | P_ADD_HL_RR | P_INC_DEC_RR | P_LD_HL_R | P_LD_R_HL | P_LD_A_RR | P_LD_RR_A | P_LD_SP_HL | P_LDH_C_A | P_LDH_A_C | P_CB_BIT_HL => do_fetch <= '1';
                when P_JR => if cc = '0' then do_fetch <= '1'; end if;
                when P_RET_CC => if cc = '0' then do_fetch <= '1'; end if;
                when others => null;
            end case;
        when EXEC3 =>
            case PATTERN is
                when P_LD_HL_N | P_LD_RR_NN | P_LDH_A_N | P_LDH_N_A | P_LD_HL_SPE | P_POP | P_CB_HL => do_fetch <= '1';
                when P_JR => if cc = '1' then do_fetch <= '1'; end if;
                when P_CALL => if cc = '0' then do_fetch <= '1'; end if;
                when P_JP => if cc = '0' then do_fetch <= '1'; end if;
                when others => null;
            end case;
        when EXEC4 =>            
            case PATTERN is
                when P_LD_A_NN | P_LD_NN_A | P_ADD_SP_E | P_PUSH | P_RET | P_RST => do_fetch <= '1';
                when P_JP => if cc = '1' then do_fetch <= '1'; end if;
                when others => null;
            end case;
        when EXEC5 =>
            case PATTERN is
                when P_LD_NN_SP => do_fetch <= '1';
                when P_RET_CC => if cc = '1' then do_fetch <= '1'; end if;
                when others => null;
            end case;
        when EXEC6 =>
            case PATTERN is
                when P_CALL => if cc = '1' then do_fetch <= '1'; end if;
                    when others => null;
                end case; 
        when others => null;
    end case;
end process fetch_proc;

process (CLK_SYS)
begin
    if rising_edge(CLK_SYS) then
        if RST = '1' then
            reg_PC <= (others => '0');
            reg_SP <= (others => '0');

            -- regs <= (others => (others => '0'));          
            regs(0) <= x"01";
            regs(1) <= x"02";
            regs(2) <= x"03";
            regs(3) <= x"04";
            regs(4) <= x"05";
            regs(5) <= x"06";
            regs(6) <= x"00";
            regs(7) <= x"07";

            reg_IR <= (others => '0');
            reg_IE <= (others => '0');
            
            RD_EN <= '0';
            WR_EN <= '0';
            cb_prefix <= '0';
            cc <= '0';
            rr_temp <= (others => '0');
            
            m_cycle_count <= (others => '0');
            
            STATE <= IDLE;    
        elsif CE_GB = '1' then
            RD_EN <= '0';
            WR_EN <= '0';
            case STATE is 
                when IDLE => 
                    if m_cycle_count = 3 then
                        STATE <= FETCH;
                    end if;    
                when FETCH => null;
                when EXEC1 =>
                    case PATTERN is
                        when P_NOP => null;
                        when P_HALT => null;
                        when P_STOP => null;
                        when P_EI =>
                            if m_cycle_count = 3 then
                                -- ime <= '1'
                            end if;
                        when P_DI =>
                            if m_cycle_count = 0 then
                                -- ime <= '0'
                            end if;
                        when P_ACC_MISC => 
                            if m_cycle_count = 0 then
                                case op_y is
                                    when "000" => -- RLCA
                                        alu_op <= ALU_RLC;
                                        alu_data_in1 <= reg_A;
                                    when "001" => -- RRCA
                                        alu_op <= ALU_RRC;
                                        alu_data_in1 <= reg_A;
                                    when "010" => -- RLA
                                        alu_op <= ALU_RL;
                                        alu_data_in1 <= reg_A;
                                        alu_flags_in <= reg_F(7 downto 4);
                                    when "011" => -- RRA
                                        alu_op <= ALU_RR;
                                        alu_data_in1 <= reg_A;
                                        alu_flags_in <= reg_F(7 downto 4);
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 3 then
                                case op_y is
                                    when "000" | "001" | "010" | "011" => 
                                        reg_A <= alu_data_out;
                                        reg_F <= "000" & alu_flags_out(0) & "0000";
                                    when "100" => -- DAA
                                        null;
                                    when "101" => -- CPL
                                        reg_A <= not reg_A;
                                        reg_F(6 downto 5) <= "11"; 
                                    when "110" => -- SCF
                                        reg_F(6 downto 5) <= "00";
                                        reg_F(4) <= '1'; 
                                    when "111" => -- CCF
                                        reg_F(6 downto 5) <= "00";
                                        reg_F(4) <= not reg_F(4); 
                                    when others => null;
                                end case;
                            end if;
                        when P_CB => null;
                        when P_CB_R => 
                            if m_cycle_count = 0 then
                                case op_x is
                                    when "00" =>
                                        case op_y is
                                            when "000" => alu_op <= ALU_RLC;
                                            when "001" => alu_op <= ALU_RRC;
                                            when "010" => alu_op <= ALU_RL;
                                            when "011" => alu_op <= ALU_RR;
                                            when "100" => alu_op <= ALU_SLA;
                                            when "101" => alu_op <= ALU_SRA;
                                            when "110" => alu_op <= ALU_SWAP;
                                            when "111" => alu_op <= ALU_SRL;
                                            when others => null;
                                        end case;
                                    when "01" => alu_op <= ALU_BIT;
                                    when "10" => alu_op <= ALU_RES;
                                    when "11" => alu_op <= ALU_SET;
                                    when others => null;
                                end case;
                                alu_bit_sel <= op_y;
                                alu_flags_in <= reg_F(7 downto 4);
                                alu_data_in1 <= regs(to_integer(unsigned(op_z)));
                            elsif m_cycle_count = 3 then
                                regs(to_integer(unsigned(op_z))) <= alu_data_out;
                                if op_x = "00" or op_x = "01" then
                                    reg_F <= alu_flags_out & "0000";
                                end if;
                            end if;
                        when P_CB_BIT_HL =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_CB_HL =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_LD_R_R => 
                            if m_cycle_count = 3 then
                                regs(to_integer(unsigned(op_y))) <= regs(to_integer(unsigned(op_z)));
                            end if;
                        when P_LD_R_N | P_LD_HL_N | P_LD_RR_NN | P_LD_NN_SP | P_LD_A_NN | P_LD_NN_A | P_LDH_A_N | P_LDH_N_A | P_ADD_SP_E | P_LD_HL_SPE | P_CALL | P_JP => 
                            if m_cycle_count = 0 then    
                                RD_EN <= '1';
                                addr_bus <= reg_PC;
                                reg_PC <= std_logic_vector(unsigned(reg_PC) + 1);
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_ALU_R =>
                            if m_cycle_count = 0 then
                                case op_y is
                                    when "000" => alu_op <= ALU_ADD;
                                    when "001" => alu_op <= ALU_ADC;
                                    when "010" => alu_op <= ALU_SUB;
                                    when "011" => alu_op <= ALU_SBC;
                                    when "100" => alu_op <= ALU_AND;
                                    when "101" => alu_op <= ALU_XOR;
                                    when "110" => alu_op <= ALU_OR;
                                    when "111" => alu_op <= ALU_CP;
                                    when others => null;
                                end case;
                                alu_data_in1 <= reg_A;
                                alu_data_in2 <= regs(to_integer(unsigned(op_z)));
                                alu_flags_in <= reg_F(7 downto 4);

                            elsif m_cycle_count = 3 then
                                reg_A <= alu_data_out;
                                reg_F <= alu_flags_out & "0000";
                            end if;
                        when P_ALU_N =>
                            if m_cycle_count = 0 then
                                case op_y is
                                    when "000" => alu_op <= ALU_ADD;
                                    when "001" => alu_op <= ALU_ADC;
                                    when "010" => alu_op <= ALU_SUB;
                                    when "011" => alu_op <= ALU_SBC;
                                    when "100" => alu_op <= ALU_AND;
                                    when "101" => alu_op <= ALU_XOR;
                                    when "110" => alu_op <= ALU_OR;
                                    when "111" => alu_op <= ALU_CP;
                                    when others => null;
                                end case;
                                RD_EN <= '1';
                                addr_bus <= reg_PC;
                                reg_PC <= std_logic_vector(unsigned(reg_PC) + 1);
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_ALU_HL =>
                            if m_cycle_count = 0 then
                                case op_y is
                                    when "000" => alu_op <= ALU_ADD;
                                    when "001" => alu_op <= ALU_ADC;
                                    when "010" => alu_op <= ALU_SUB;
                                    when "011" => alu_op <= ALU_SBC;
                                    when "100" => alu_op <= ALU_AND;
                                    when "101" => alu_op <= ALU_XOR;
                                    when "110" => alu_op <= ALU_OR;
                                    when "111" => alu_op <= ALU_CP;
                                    when others => null;
                                end case;
                                RD_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;    
                        when P_ADD_HL_RR =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADD;
                                alu_data_in1 <= reg_L;
                                case op_p is
                                    when "00" => alu_data_in2 <= reg_C;
                                    when "01" => alu_data_in2 <= reg_E;
                                    when "10" => alu_data_in2 <= reg_L;
                                    when "11" => alu_data_in2 <= reg_SP(7 downto 0);
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 3 then
                                reg_L <= alu_data_out;
                                reg_F(4) <= alu_flags_out(0);
                                STATE <= EXEC2;
                            end if;
                        when P_INC_R =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADD;
                                alu_data_in1 <= regs(to_integer(unsigned(op_y)));
                                alu_data_in2 <= x"01";
                            elsif m_cycle_count = 3 then
                                regs(to_integer(unsigned(op_y))) <= alu_data_out;
                                reg_F <= alu_flags_out(3 downto 1) & reg_F(4) & "0000";
                            end if;
                        when P_DEC_R =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_SUB;
                                alu_data_in1 <= regs(to_integer(unsigned(op_y)));
                                alu_data_in2 <= x"01";
                            elsif m_cycle_count = 3 then
                                regs(to_integer(unsigned(op_y))) <= alu_data_out;
                                reg_F <= alu_flags_out(3 downto 1) & reg_F(4) & "0000";
                            end if;
                        when P_INC_DEC_RR =>
                            if m_cycle_count = 0 then
                                case op_p is
                                    when "00" => rr_temp <= unsigned(reg_B) & unsigned(reg_C);
                                    when "01" => rr_temp <= unsigned(reg_D) & unsigned(reg_E);
                                    when "10" => rr_temp <= unsigned(reg_H) & unsigned(reg_L);
                                    when "11" => rr_temp <= unsigned(reg_SP);
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 1 then
                                if op_q = '0' then
                                    rr_temp <= rr_temp + 1;
                                else 
                                    rr_temp <= rr_temp - 1;
                                end if;
                            elsif m_cycle_count = 3 then
                                case op_p is
                                    when "00" => reg_B <= std_logic_vector(rr_temp(15 downto 8)); reg_C <= std_logic_vector(rr_temp(7 downto 0));
                                    when "01" => reg_D <= std_logic_vector(rr_temp(15 downto 8)); reg_E <= std_logic_vector(rr_temp(7 downto 0));
                                    when "10" => reg_H <= std_logic_vector(rr_temp(15 downto 8)); reg_L <= std_logic_vector(rr_temp(7 downto 0));
                                    when "11" => reg_SP <= std_logic_vector(rr_temp);
                                    when others => null;
                                end case;
                                STATE <= EXEC2;
                            end if;
                        when P_LD_HL_R =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                                data_bus_out <= regs(to_integer(unsigned(op_z)));
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC2;    
                            end if;
                        when P_LD_R_HL => 
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                            elsif m_cycle_count = 3 then
                                regs(to_integer(unsigned(op_y))) <= data_bus_in;
                                STATE <= EXEC2;    
                            end if;
                        when P_LD_A_RR =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                case op_p is
                                    when "00" => addr_bus <= reg_B & reg_C;
                                    when "01" => addr_bus <= reg_D & reg_E;
                                    when "10" => addr_bus <= reg_H & reg_L; rr_temp <= (unsigned(reg_H) & unsigned(reg_L)) + 1;
                                    when "11" => addr_bus <= reg_H & reg_L; rr_temp <= (unsigned(reg_H) & unsigned(reg_L)) - 1;
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 3 then
                                if op_p = "10" or op_p = "11" then
                                    reg_H <= std_logic_vector(rr_temp(15 downto 8));
                                    reg_L <= std_logic_vector(rr_temp(7 downto 0));
                                end if;
                                reg_A <= data_bus_in;
                                STATE <= EXEC2;    
                            end if;
                        when P_LD_RR_A =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                case op_p is
                                    when "00" => addr_bus <= reg_B & reg_C;
                                    when "01" => addr_bus <= reg_D & reg_E;
                                    when "10" => addr_bus <= reg_H & reg_L; rr_temp <= (unsigned(reg_H) & unsigned(reg_L)) + 1;
                                    when "11" => addr_bus <= reg_H & reg_L; rr_temp <= (unsigned(reg_H) & unsigned(reg_L)) - 1;
                                    when others => null;
                                end case;
                                data_bus_out <= reg_A;
                            elsif m_cycle_count = 3 then
                                if op_p = "10" or op_p = "11" then
                                    reg_H <= std_logic_vector(rr_temp(15 downto 8));
                                    reg_L <= std_logic_vector(rr_temp(7 downto 0));
                                end if;
                                STATE <= EXEC2;    
                            end if;
                        when P_LD_SP_HL =>
                            if m_cycle_count = 3 then
                                reg_SP <= reg_H & reg_L;
                                STATE <= EXEC2;
                            end if;
                        when P_LDH_A_C => 
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus<= x"FF" & reg_C;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_LDH_C_A =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus<= x"FF" & reg_C;
                                data_bus_out <= reg_A;
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC2;
                            end if;
                        when P_PUSH | P_RST =>
                            if m_cycle_count = 3 then
                                reg_SP <= std_logic_vector(unsigned(reg_SP) - 1);
                                STATE <= EXEC2;
                            end if;
                        when P_POP | P_RET =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_SP;
                                reg_SP <= std_logic_vector(unsigned(reg_SP) + 1);
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_JR =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_PC;
                                reg_PC <= std_logic_vector(unsigned(reg_PC) + 1);
                                case op_y is
                                    when "011" => cc <= '1';
                                    when "100" => cc <= not reg_F(7);
                                    when "101" => cc <= reg_F(7);
                                    when "110" => cc <= not reg_F(4);
                                    when "111" => cc <= reg_F(4);
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC2;
                            end if;
                        when P_RET_CC =>
                            if m_cycle_count = 3 then
                                case op_y(1 downto 0) is
                                    when "00" => cc <= not reg_F(7);
                                    when "01" => cc <= reg_F(7);
                                    when "10" => cc <= not reg_F(4);
                                    when "11" => cc <= reg_F(4);
                                    when others => null;
                                end case;
                                STATE <= EXEC2;
                            end if;
                        when P_JP_HL =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                                reg_PC <= std_logic_vector((unsigned(reg_H) & unsigned(reg_L)) + 1);
                            elsif m_cycle_count = 3 then
                                reg_IR <= data_bus_in;
                                STATE <= EXEC1;
                            end if;
                        when others => NULL; 
                    end case;
                when EXEC2 =>
                    case PATTERN is
                        when P_LD_RR_A | P_LD_A_RR | P_LD_R_HL | P_LD_HL_R | P_LD_SP_HL | P_INC_DEC_RR | P_LDH_C_A => null;
                        when P_CB_HL =>
                            if m_cycle_count = 0 then
                                case op_x is
                                    when "00" =>
                                        case op_y is
                                            when "000" => alu_op <= ALU_RLC;
                                            when "001" => alu_op <= ALU_RRC;
                                            when "010" => alu_op <= ALU_RL;
                                            when "011" => alu_op <= ALU_RR;
                                            when "100" => alu_op <= ALU_SLA;
                                            when "101" => alu_op <= ALU_SRA;
                                            when "110" => alu_op <= ALU_SWAP;
                                            when "111" => alu_op <= ALU_SRL;
                                            when others => null;
                                        end case;
                                    when "10" => alu_op <= ALU_RES;
                                    when "11" => alu_op <= ALU_SET;
                                    when others => null;
                                end case;
                                alu_flags_in <= reg_F(7 downto 4);
                                alu_bit_sel <= op_y;
                                alu_data_in1 <= reg_Z;
                            elsif m_cycle_count = 3 then
                                WR_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                                data_bus_out <= alu_data_out;
                                if op_x = "00" then
                                    reg_F <= alu_flags_out & "0000";
                                end if;
                                STATE <= EXEC3;
                            end if;
                        when P_CB_BIT_HL =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_BIT;
                                alu_bit_sel <= op_y;
                                alu_flags_in <= reg_F(7 downto 4);
                                alu_data_in1 <= reg_Z;
                            elsif m_cycle_count = 3 then
                                reg_F <= alu_flags_out & "0000";
                            end if;
                        when P_LD_R_N => 
                            if m_cycle_count = 3 then
                                regs(to_integer(unsigned(op_y))) <= reg_Z;
                            end if;
                        when P_ALU_N =>
                            if m_cycle_count = 0 then
                                alu_data_in1 <= reg_A;
                                alu_data_in2 <= reg_Z;
                                alu_flags_in <= reg_F(7 downto 4);
                            elsif m_cycle_count = 3 then
                                reg_A <= alu_data_out;
                                reg_F <= alu_flags_out & "0000";
                            end if;
                        when P_ALU_HL =>
                            if m_cycle_count = 0 then
                                alu_data_in1 <= reg_A;
                                alu_data_in2 <= reg_Z;
                                alu_flags_in <= reg_F(7 downto 4);
                            elsif m_cycle_count = 3 then
                                reg_A <= alu_data_out;
                                reg_F <= alu_flags_out & "0000";
                            end if;
                        when P_ADD_HL_RR =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADC;
                                alu_data_in1 <= reg_H;
                                case op_p is
                                    when "00" => alu_data_in2 <= reg_B;
                                    when "01" => alu_data_in2 <= reg_D;
                                    when "10" => alu_data_in2 <= reg_H;
                                    when "11" => alu_data_in2 <= reg_SP(15 downto 8);
                                    when others => null;
                                end case;
                                alu_flags_in <= reg_F(7 downto 4);
                            elsif m_cycle_count = 3 then
                                reg_H <= alu_data_out;
                                reg_F <= reg_F(7) & '0' & alu_flags_out(1 downto 0) & "0000";
                            end if;
                        when P_LD_HL_N =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_H & reg_L;
                                data_bus_out <= reg_Z;
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC3;
                            end if;
                        when P_LD_RR_NN | P_LD_NN_SP | P_LD_A_NN | P_LD_NN_A =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_PC;
                                reg_PC <= std_logic_vector(unsigned(reg_PC) + 1);
                            elsif m_cycle_count = 3 then
                                reg_W <= data_bus_in;
                                STATE <= EXEC3;
                            end if;
                        when P_LDH_A_C => 
                            if m_cycle_count = 3 then
                                reg_A <= reg_Z;
                            end if;
                        when P_LDH_A_N =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus<= x"FF" & reg_Z;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC3;
                            end if;
                        when P_LDH_N_A => 
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus<= x"FF" & reg_Z;
                                data_bus_out <= reg_A;
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC3;
                            end if;
                        when P_ADD_SP_E =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADD;
                                alu_data_in1 <= reg_SP(7 downto 0);
                                alu_data_in2 <= reg_Z;
                            elsif m_cycle_count = 3 then
                                reg_W <= alu_data_out;
                                reg_F <= "00" & alu_flags_out(1 downto 0) & "0000";
                                STATE <= EXEC3;
                            end if;
                        when P_LD_HL_SPE =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADD;
                                alu_data_in1 <= reg_SP(7 downto 0);
                                alu_data_in2 <= reg_Z;
                            elsif m_cycle_count = 3 then
                                reg_L <= alu_data_out;
                                reg_F <= "00" & alu_flags_out(1 downto 0) & "0000";
                                STATE <= EXEC3;
                            end if;
                        when P_PUSH =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_SP;
                                reg_SP <= std_logic_vector(unsigned(reg_SP) - 1);
                                case op_p is
                                    when "00" => data_bus_out <= reg_B;
                                    when "01" => data_bus_out <= reg_D;
                                    when "10" => data_bus_out <= reg_H;
                                    when "11" => data_bus_out <= reg_A;
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC3;
                            end if;
                        when P_POP | P_RET =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_SP;
                                reg_SP <= std_logic_vector(unsigned(reg_SP) + 1);
                            elsif m_cycle_count = 3 then
                                reg_W <= data_bus_in;
                                STATE <= EXEC3;
                            end if;
                        when P_JR =>
                            if cc = '1' then
                                if m_cycle_count = 0 then
                                    alu_op <= ALU_ADD;
                                    alu_data_in1 <= reg_PC(7 downto 0);
                                    alu_data_in2 <= reg_Z;
                                elsif m_cycle_count = 1 then
                                    reg_PC(7 downto 0) <= alu_data_out;
                                    alu_op <= ALU_ADC;
                                    alu_data_in1 <= reg_PC(15 downto 8);
                                    alu_data_in2 <= (others => reg_Z(7));
                                    alu_flags_in <= "000" & alu_flags_out(0);
                                elsif m_cycle_count = 3 then
                                    reg_PC(15 downto 8) <= alu_data_out;
                                    STATE <= EXEC3;
                                end if;
                            end if;
                        when P_CALL | P_JP =>
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_PC;
                                reg_PC <= std_logic_vector(unsigned(reg_PC) + 1);
                                if reg_IR = x"CD" or reg_IR = x"C3" then
                                    cc <= '1';
                                else
                                    case op_y(1 downto 0) is
                                        when "00" => cc <= not reg_F(7);
                                        when "01" => cc <= reg_F(7);
                                        when "10" => cc <= not reg_F(4);
                                        when "11" => cc <= reg_F(4);
                                        when others => null;
                                    end case;
                                end if;
                            elsif m_cycle_count = 3 then
                                reg_W <= data_bus_in;
                                STATE <= EXEC3;
                            end if;
                        when P_RET_CC =>
                            if cc = '1' then
                                if m_cycle_count = 0 then
                                    RD_EN <= '1';
                                    addr_bus <= reg_SP;
                                    reg_SP <= std_logic_vector(unsigned(reg_SP) + 1);
                                elsif m_cycle_count = 3 then
                                    reg_Z <= data_bus_in;
                                    STATE <= EXEC3;
                                end if;
                            end if;
                        when P_RST =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_SP;
                                data_bus_out <= reg_PC(15 downto 8);
                                reg_SP <= std_logic_vector(unsigned(reg_SP) - 1);
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC3;
                            end if;
                        when others => NULL; 
                    end case;
                when EXEC3 =>
                    case PATTERN is
                        when P_LD_HL_N | P_LDH_N_A | P_JR | P_CB_HL => null;
                        when P_LD_RR_NN =>
                            if m_cycle_count = 3 then
                                case op_p is
                                    when "00" => reg_B <= reg_W; reg_C <= reg_Z;
                                    when "01" => reg_D <= reg_W; reg_E <= reg_Z;
                                    when "10" => reg_H <= reg_W; reg_L <= reg_Z;
                                    when "11" => reg_SP <= reg_W & reg_Z;
                                    when others => null;
                                end case;
                            end if;
                        when P_LD_NN_SP =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_W & reg_Z;
                                data_bus_out <= reg_SP(7 downto 0);
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC4;
                            end if;
                        when P_LD_A_NN => 
                            if m_cycle_count = 0 then
                                RD_EN <= '1';
                                addr_bus <= reg_W & reg_Z;
                            elsif m_cycle_count = 3 then
                                reg_Z <= data_bus_in;
                                STATE <= EXEC4;
                            end if;
                        when P_LD_NN_A =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_W & reg_Z;
                                data_bus_out <= reg_A;
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC4;
                            end if;
                        when P_LDH_A_N =>
                            if m_cycle_count = 3 then
                                reg_A <= reg_Z;
                            end if;
                        when P_ADD_SP_E =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADC;
                                alu_data_in1 <= reg_SP(15 downto 8);
                                if reg_Z(7) = '1' then
                                    alu_data_in2 <= x"FF";
                                else
                                    alu_data_in2 <= x"00";
                                end if;
                                alu_flags_in <= reg_F(7 downto 4);
                            elsif m_cycle_count = 3 then
                                reg_Z <= alu_data_out;
                                STATE <= EXEC4;
                            end if;
                        when P_LD_HL_SPE =>
                            if m_cycle_count = 0 then
                                alu_op <= ALU_ADC;
                                alu_data_in1 <= reg_SP(15 downto 8);
                                if reg_Z(7) = '1' then
                                    alu_data_in2 <= x"FF";
                                else
                                    alu_data_in2 <= x"00";
                                end if;
                                alu_flags_in <= reg_F(7 downto 4);
                            elsif m_cycle_count = 3 then
                                reg_H <= alu_data_out;
                            end if;
                        when P_PUSH =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_SP;
                                case op_p is
                                    when "00" => data_bus_out <= reg_C;
                                    when "01" => data_bus_out <= reg_E;
                                    when "10" => data_bus_out <= reg_L;
                                    when "11" => data_bus_out <= reg_F;
                                    when others => null;
                                end case;
                            elsif m_cycle_count = 3 then
                                STATE <= EXEC4;
                            end if;
                        when P_POP =>
                            if m_cycle_count = 3 then
                                case op_p is
                                    when "00" => reg_B <= reg_W; reg_C <= reg_Z;
                                    when "01" => reg_D <= reg_W; reg_E <= reg_Z;
                                    when "10" => reg_H <= reg_W; reg_L <= reg_Z;
                                    when "11" => reg_A <= reg_W; reg_F <= reg_Z(7 downto 4) & "0000";
                                    when others => null;
                                end case;
                            end if;
                        when P_CALL =>
                            if m_cycle_count = 3 and cc = '1' then
                                reg_SP <= std_logic_vector(unsigned(reg_SP) - 1);
                                STATE <= EXEC4;
                            end if;
                        when P_RET =>
                            if m_cycle_count = 3 then
                                reg_PC <= reg_W & reg_Z;
                                STATE <= EXEC4;
                            end if;
                        when P_JP =>
                            if cc = '1' and m_cycle_count = 3 then
                                reg_PC <= reg_W & reg_Z;
                                STATE <= EXEC4;
                            end if;
                        when P_RET_CC =>
                            if cc = '1' then
                                if m_cycle_count = 0 then
                                    RD_EN <= '1';
                                    addr_bus <= reg_SP;
                                    reg_SP <= std_logic_vector(unsigned(reg_SP) + 1);
                                elsif m_cycle_count = 3 then
                                    reg_W <= data_bus_in;
                                    STATE <= EXEC4;
                                end if;
                            end if;
                        when P_RST =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= reg_SP;
                                data_bus_out <= reg_PC(7 downto 0);
                            elsif m_cycle_count = 3 then
                                reg_PC <= x"00" & "00" & op_y & "000";
                                STATE <= EXEC4;
                            end if;
                        when others => NULL; 
                    end case;
                when EXEC4 =>
                    case PATTERN is
                        when P_LD_NN_A | P_PUSH | P_RET | P_RST | P_JP => null;
                        when P_LD_A_NN =>
                            if m_cycle_count = 0 then
                                reg_A <= reg_Z;
                            end if;
                        when P_LD_NN_SP =>
                            if m_cycle_count = 0 then
                                WR_EN <= '1';
                                addr_bus <= std_logic_vector((unsigned(reg_W) & unsigned(reg_Z)) + 1);
                                data_bus_out <= reg_SP(15 downto 8);
                            elsif m_cycle_count = 3 then   
                                STATE <= EXEC5;
                            end if;
                        when P_ADD_SP_E =>
                            if m_cycle_count = 3 then
                                reg_SP <= reg_Z & reg_W;
                            end if;
                        when P_CALL =>
                            if cc = '1' then
                                if m_cycle_count = 0 then
                                    WR_EN <= '1';
                                    addr_bus <= reg_SP;
                                    data_bus_out <= reg_PC(15 downto 8);
                                elsif m_cycle_count = 3 then
                                    reg_SP <= std_logic_vector(unsigned(reg_SP) - 1);
                                    STATE <= EXEC5;
                                end if;
                            end if;
                        when P_RET_CC =>
                            if m_cycle_count = 3 and cc = '1' then
                                reg_PC <= reg_W & reg_Z;
                                STATE <= EXEC5;
                            end if;
                        when others => NULL; 
                    end case;
                when EXEC5 =>
                    case PATTERN is
                        when P_LD_NN_SP | P_RET_CC => null;
                        when P_CALL =>
                            if cc = '1' then
                                if m_cycle_count = 0 then
                                    WR_EN <= '1';
                                    addr_bus <= reg_SP;
                                    data_bus_out <= reg_PC(7 downto 0);
                                elsif m_cycle_count = 3 then
                                    reg_PC <= reg_W & reg_Z;
                                    STATE <= EXEC6;
                                end if;
                            end if;
                        when others => NULL; 
                    end case;
                when EXEC6 =>
                    case PATTERN is
                        when P_CALL => null;
                        when others => NULL; 
                    end case;
                    
                when others => STATE <= IDLE;
            end case;
            
            if do_fetch = '1' then
                if m_cycle_count = 0 then
                    RD_EN <= '1';
                    addr_bus <= reg_PC;
                    reg_PC <= std_logic_vector(unsigned(reg_PC) + 1);
                elsif m_cycle_count = 3 then
                    reg_IR <= data_bus_in;
                    if PATTERN = P_CB then
                        cb_prefix <= '1';
                    else 
                        cb_prefix <= '0';
                    end if;
                    STATE <= EXEC1;
                end if;   
            end if;

            m_cycle_count <= m_cycle_count + 1;
            
        end if;
    end if;
end process;

end Behavioral;