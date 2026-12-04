#include "asgore_checkpoint.hpp"
#include "profile.hpp"
#include "items.hpp"
#include <cmath>
#include <fstream>
#include <iomanip>
#include <limits>
#include <sstream>

namespace {
auto checkpointPath() { return profileDirectory()/"asgore-phase-1-5.sav"; }
constexpr char signature[]="UTPR-Asgore-1";
constexpr char openingSignature[]="UTPR-Asgore-Opening-1";
constexpr char phaseTwoSignature[]="UTPR-Asgore-2";
constexpr char counterSignature[]="UTPR-Asgore-Counter-1";
}

std::optional<AsgoreCheckpoint> readAsgoreCheckpoint() {
    const auto path=checkpointPath();
    std::error_code ec;
    if(std::filesystem::file_size(path,ec)>65536 || ec) return {};
    std::ifstream in(path,std::ios::binary);
    AsgoreCheckpoint save;
    auto& p=save.player;
    int count;
    std::string version;
    if(!(in>>version) || (version!=signature && version!=openingSignature && version!=counterSignature && version!=phaseTwoSignature) ||
       !(in>>p.level>>p.hp>>p.maxhp>>save.attack>>p.defense>>p.exp>>p.gold>>save.speed
           >>save.attempt>>save.hate>>save.burning>>save.burnElapsed
           >>std::quoted(p.name)>>std::quoted(p.weapon)>>std::quoted(p.armor)>>count)) return {};
    if(p.level<1 || p.level>99 || !std::isfinite(p.hp) || p.hp<=0 || p.hp>999 ||
       !std::isfinite(p.maxhp) || p.maxhp<1 || p.maxhp>999 || std::floor(p.maxhp)!=p.maxhp ||
       !std::isfinite(save.speed) || save.attempt<1 || save.burning<0 || save.burning>1 ||
       !std::isfinite(save.burnElapsed) || save.burnElapsed<0 || count<0 || count>8) return {};
    save.phaseTwo=version==phaseTwoSignature;
    if(auto gear=utpr::asgoreStartingGear(p.weapon)) p.weapon=gear->name;
    if(auto gear=utpr::asgoreStartingGear(p.armor)) p.armor=gear->name;
    save.opening=version==openingSignature;
    save.counterTurn=version==counterSignature;
    for(int i=0;i<count;++i) {
        std::string item;
        if(!(in>>std::quoted(item)) || item.empty()) return {};
        utpr::migrateSavedItemName(item);
        p.items.push_back(item);
    }
    in>>std::ws;
    if(!in.eof()) {
        std::string field;
        if(!(in>>field>>save.charge) || field!="charge" || save.charge<0 || save.opening) return {};
        in>>std::ws;
        if(!in.eof()) {
            if(!(in>>field>>save.armorPhases>>save.counter>>save.endure>>save.tauntPending) ||
               field!="effects" || save.armorPhases<0) return {};
            in>>std::ws;
            if(!in.eof()) {
                if(!(in>>save.healCooldown) || save.healCooldown<0 || save.healCooldown>5) return {};
                in>>std::ws;
                if(!in.eof()) return {};
            }
        }
    }
    return save;
}

AsgoreContinuation asgoreContinuation(const std::optional<AsgoreCheckpoint>& checkpoint) {
    auto epilogue=savedWorldTime(asgoreEpilogueSaveKey);
    if(!checkpoint) return epilogue?AsgoreContinuation::epilogue:AsgoreContinuation::none;
    std::error_code ec;
    if(epilogue && *epilogue>=std::filesystem::last_write_time(checkpointPath(),ec) && !ec)
        return AsgoreContinuation::epilogue;
    return AsgoreContinuation::battle;
}

void writeAsgoreCheckpoint(const AsgoreCheckpoint& save) {
    const auto& p=save.player;
    std::ostringstream out;
    const char* version=signature;
    if(save.phaseTwo) version=phaseTwoSignature;
    else if(save.opening) version=openingSignature;
    else if(save.counterTurn) version=counterSignature;
    out<<std::setprecision(std::numeric_limits<double>::max_digits10)
       <<version<<'\n'<<p.level<<' '<<p.hp<<' '<<p.maxhp<<' '<<save.attack<<' '<<p.defense
       <<' '<<p.exp<<' '<<p.gold<<' '<<save.speed<<'\n'
       <<save.attempt<<' '<<save.hate<<' '<<save.burning<<' '<<save.burnElapsed<<'\n'
       <<std::quoted(p.name)<<' '<<std::quoted(p.weapon)<<' '<<std::quoted(p.armor)<<'\n'
       <<p.items.size()<<'\n';
    for(const auto& item:p.items) out<<std::quoted(item)<<'\n';
    if(!save.opening) {
        const bool active=save.armorPhases>0 || save.counter || save.endure || save.tauntPending || save.healCooldown>0;
        if(save.charge>0 || active) out<<"charge "<<save.charge<<'\n';
        if(active) {
            out<<"effects "<<save.armorPhases<<' '<<save.counter<<' '<<save.endure<<' '<<save.tauntPending;
            if(save.healCooldown>0) out<<' '<<save.healCooldown;
            out<<'\n';
        }
    }
    writeProfileFile(checkpointPath(),out.str());
}
