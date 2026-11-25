// DESCRIPTION
// GrammarGenerator.pde
// Generates one random sequence of letters A, B, C, and D on demand.
// The selected sequence has a uniformly chosen position in the complete
// set of all possible grammars of lengths 1 through maxTotalLength.
//
// Example with maxTotalLength=3:
// Length 1: A, B, C, D
// Length 2: AA, AB, AC, AD, BA, BB, BC, BD, CA, CB, CC, CD, DA, DB, DC, DD
// Length 3: AAA, AAB, AAC, AAD, ... DDD
//
// Repeated letters are unrestricted. The only limit is total string length.
//
// NOTE on arithmetic precision: sum_{k=1}^{max} 4^k vastly exceeds the range
// of a Java long once max exceeds 31 (4^32 wraps to 0 in a signed long).
// To keep the documented uniform-over-all-grammars property valid across the
// full supported range of 1..99, all count and index arithmetic uses
// java.math.BigInteger. Per-call cost is a few dozen BigInteger operations,
// which is negligible.

// CODE
import java.math.BigInteger;
import java.util.Random;

class GrammarGenerator {
  int maxTotalLength;
  final String letters = "ABCD";
  // Single source of truth for the generator's upper bound on grammar length.
  // Referenced here and (via GrammarGenerator.GRAMMAR_LENGTH_HARD_LIMIT) from the sketch's
  // GRAMMAR MAX field validation, so the two cannot drift apart and produce
  // an uncaught IllegalArgumentException from the UI.
  public static final int GRAMMAR_LENGTH_HARD_LIMIT = 99;
  BigInteger totalCount;
  private final Random random = new Random();

  // Constructor with default maximum total grammar length of 11.
  GrammarGenerator() {
    this(11);
  }

  // Constructor with custom maximum total grammar length.
  GrammarGenerator(int maxLen) {
    setMaxTotalLength(maxLen);
  }

  // Change the maximum dynamically without generating or storing grammars.
  void setMaxTotalLength(int maxLen) {
    if (maxLen < 1) {
      throw new IllegalArgumentException("Maximum grammar length must be at least 1.");
    }
    if (maxLen > GRAMMAR_LENGTH_HARD_LIMIT) {
      throw new IllegalArgumentException(
        "Maximum grammar length cannot exceed " + GRAMMAR_LENGTH_HARD_LIMIT + ".");
    }

    maxTotalLength = maxLen;
    totalCount = calculateTotalCount(maxTotalLength);
  }

  // Sum 4^1 + 4^2 + ... + 4^maxTotalLength as a BigInteger; exact for any
  // supported maxTotalLength (1..99) without the long-overflow bug.
  BigInteger calculateTotalCount(int maxLen) {
    BigInteger count = BigInteger.ZERO;
    BigInteger sequencesAtLength = BigInteger.ONE;
    BigInteger four = BigInteger.valueOf(4);

    for (int len = 1; len <= maxLen; len++) {
      sequencesAtLength = sequencesAtLength.multiply(four);
      count = count.add(sequencesAtLength);
    }

    return count;
  }

  String getRandomGrammar() {
    // Uniform random index in [0, totalCount) via rejection sampling.
    BigInteger randomIndex;
    do {
      randomIndex = new BigInteger(totalCount.bitLength(), random);
    } while (randomIndex.compareTo(totalCount) >= 0);

    // Determine which length contains the selected index.
    int selectedLength = 1;
    BigInteger sequencesAtLength = BigInteger.valueOf(4);
    BigInteger four = BigInteger.valueOf(4);

    while (randomIndex.compareTo(sequencesAtLength) >= 0) {
      randomIndex = randomIndex.subtract(sequencesAtLength);
      selectedLength++;
      sequencesAtLength = sequencesAtLength.multiply(four);
    }

    // Convert the index within that length into a base-4 sequence.
    // Leading zero digits are retained, so every selected sequence has
    // exactly selectedLength letters.
    char[] result = new char[selectedLength];

    for (int position = selectedLength - 1; position >= 0; position--) {
      BigInteger[] divRem = randomIndex.divideAndRemainder(four);
      randomIndex = divRem[0];
      result[position] = letters.charAt(divRem[1].intValue());
    }

    String selected = new String(result);
    println("GrammarGenerator: Selected random grammar (" + selectedLength + " chars): " + selected);
    return selected;
  }

  BigInteger getTotalCount() {
    return totalCount;
  }

  int getMaxTotalLength() {
    return maxTotalLength;
  }
}