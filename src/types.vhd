--Specify custom types to pass array of weights to each neuron + array of std_logic_vectors as input
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
package types is
    --type input_array is array(natural range <>) of std_logic_vector; --input port neuron
--    type weights is array (natural range <>) of integer range -128 to 127; --array containing weights of each neuron
   type weights is array (0 to 39) of integer range -128 to 127; --array containing weights of each neuron
end package;