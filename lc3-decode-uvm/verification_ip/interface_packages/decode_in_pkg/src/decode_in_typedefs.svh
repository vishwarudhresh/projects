//----------------------------------------------------------------------------
// decode_in_typedefs
//
// LC-3 opcodes (instruction bits [15:12]) implemented by the LC3 pipeline
// used in this course. JSR (4'b0100), RTI (4'b1000), TRAP (4'b1111) and the
// reserved opcode 4'b1101 are not implemented by the design or by the
// provided decode_model(), so they are not valid stimulus.
// Names are prefixed (OP_) so they never collide with lc3_prediction_pkg's
// opcode_t literals when both packages are imported into the same scope.
//----------------------------------------------------------------------------
typedef enum bit [3:0] {
  OP_BR  = 4'b0000,
  OP_ADD = 4'b0001,
  OP_LD  = 4'b0010,
  OP_ST  = 4'b0011,
  OP_AND = 4'b0101,
  OP_LDR = 4'b0110,
  OP_STR = 4'b0111,
  OP_NOT = 4'b1001,
  OP_LDI = 4'b1010,
  OP_STI = 4'b1011,
  OP_JMP = 4'b1100,
  OP_LEA = 4'b1110
} decode_in_op_t;
