#ifndef PCH_H
#define PCH_H

#include "Engine_Define.h"
#include "Client_Define.h"

// Client-wide Engine surface.
#include "Game.h"
#include "GameObject.h"
#include "LayerRegistry.h"
#include "Navigation.h"
#include "SpdLogger.h"
#include "TagRegistry.h"

#include <fstream>
#include <regex>

#define Byte MinizipByte
#include <minizip/unzip.h>
#include <minizip/iowin32.h>
#undef Byte

#include <pugixml.hpp>

#endif //PCH_H
