// Compatibility shim for legacy vendor blobs that were built against
// pre-Android-16 android::base overloads removed from platform libbase.

#include <cstddef>
#include <string>
#include <vector>
#include <unistd.h>

namespace android {
namespace base {

// ABI-compatible mirror of android::base::borrowed_fd (single int fd).
class borrowed_fd {
 public:
  borrowed_fd() = default;
  explicit borrowed_fd(int fd) : fd_(fd) {}
  int get() const { return fd_; }
  explicit operator bool() const { return fd_ != -1; }

 private:
  int fd_ = -1;
};

std::string Basename(const std::string& path) {
  auto pos = path.rfind('/');
  if (pos == std::string::npos) return path;
  return path.substr(pos + 1);
}

std::string Trim(const std::string& s) {
  const char* ws = " \t\n\r\f\v";
  auto begin = s.find_first_not_of(ws);
  if (begin == std::string::npos) return std::string();
  auto end = s.find_last_not_of(ws);
  return s.substr(begin, end - begin + 1);
}

bool WriteStringToFd(const std::string& s, borrowed_fd fd) {
  const char* p = s.data();
  size_t n = s.size();
  while (n > 0) {
    ssize_t r = ::write(fd.get(), p, n);
    if (r <= 0) return false;
    p += static_cast<size_t>(r);
    n -= static_cast<size_t>(r);
  }
  return true;
}

// Force the exact Itanium-mangled symbol name expected by the vendor blobs.
std::string JoinCompat(const std::vector<std::string>& parts, char sep)
    __asm__("_ZN7android4base4JoinINSt3__16vectorINS2_12basic_stringIcNS2_11char_traitsIcEENS2_9allocatorIcEEEENS7_IS9_EEEEcEES9_RKT_T0_");

std::string JoinCompat(const std::vector<std::string>& parts, char sep) {
  std::string result;
  bool first = true;
  for (const auto& p : parts) {
    if (!first) result += sep;
    result += p;
    first = false;
  }
  return result;
}

}  // namespace base
}  // namespace android
